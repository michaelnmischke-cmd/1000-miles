import Foundation
import Observation
import AuthenticationServices
import FirebaseAuth
import FirebaseFirestore

/// Everything social: signing in, your profile, your groups, everyone's shared totals and high fives.
///
/// Firestore layout (rules in firestore.rules):
/// - users/{uid}: your name and emoji (only you can read it)
/// - groups/{groupId}: name, owner, member list, invite code
/// - groups/{groupId}/members/{uid}: each member's totals (miles and side trails)
/// - groups/{groupId}/highFives/{id}: high fives waiting to be seen
/// - invites/{code}: which group a 6-letter code joins
@MainActor
@Observable
final class SocialStore {
    enum State: Equatable {
        /// The Firebase settings file isn't in the app yet.
        case notSetUp
        case loading
        case signedOut
        /// Signed in, but hasn't picked a name and emoji yet.
        case needsProfile
        case ready
    }

    private(set) var state: State
    private(set) var uid: String?
    private(set) var profile: Profile?
    /// First name from Apple, offered as the default display name.
    private(set) var suggestedName = ""
    private(set) var groups: [TrailGroup] = []
    /// Members' totals, by group id.
    private(set) var members: [String: [MemberStats]] = [:]
    /// High fives you haven't seen yet, with the group each came from.
    private(set) var pendingHighFives: [PendingHighFive] = []
    var errorMessage: String?

    @ObservationIgnored private var currentNonce: String?
    @ObservationIgnored private var authHandle: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var groupsListener: ListenerRegistration?
    @ObservationIgnored private var memberListeners: [String: ListenerRegistration] = [:]
    @ObservationIgnored private var highFiveListeners: [String: ListenerRegistration] = [:]
    /// Your latest totals, so they can be sent to a group you just joined.
    @ObservationIgnored private var localStats: LocalStats?
    @ObservationIgnored private var pushedToGroups: Set<String> = []

    private var db: Firestore { Firestore.firestore() }

    init() {
        state = Backend.isConfigured ? .loading : .notSetUp
        guard Backend.isConfigured else { return }
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let uid = user?.uid
            Task { @MainActor in await self?.userChanged(uid) }
        }
    }

    // MARK: - Signing in

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = AppleSignInNonce.random()
        currentNonce = nonce
        request.requestedScopes = [.fullName]
        request.nonce = AppleSignInNonce.sha256(nonce)
    }

    func finishSignIn(_ result: Result<ASAuthorization, Error>) async {
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled {
                errorMessage = "Couldn't sign in with Apple: \(error.localizedDescription)"
            }
        case .success(let authorization):
            guard let apple = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = apple.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8),
                  let nonce = currentNonce else {
                errorMessage = "Sign in with Apple didn't return what we needed. Please try again."
                return
            }
            if let given = apple.fullName?.givenName, !given.isEmpty { suggestedName = given }
            let credential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: nonce, fullName: apple.fullName)
            do {
                _ = try await Auth.auth().signIn(with: credential)
            } catch {
                errorMessage = "Couldn't sign in: \(error.localizedDescription)"
            }
        }
    }

    func signOut() {
        do {
            try Auth.auth().signOut()
        } catch {
            errorMessage = "Couldn't sign out: \(error.localizedDescription)"
        }
    }

    private func userChanged(_ newUID: String?) async {
        guard newUID != uid || state == .loading else { return }
        stopListening()
        uid = newUID
        profile = nil
        groups = []
        members = [:]
        pendingHighFives = []
        pushedToGroups = []

        guard let newUID else {
            state = .signedOut
            return
        }
        state = .loading
        do {
            let snapshot = try await db.collection("users").document(newUID).getDocument()
            if snapshot.exists, let saved = try? snapshot.data(as: Profile.self) {
                profile = saved
                state = .ready
                listenToGroups()
            } else {
                state = .needsProfile
            }
        } catch {
            errorMessage = "Couldn't load your profile: \(error.localizedDescription)"
            state = .needsProfile
        }
    }

    // MARK: - Profile

    func saveProfile(displayName: String, emoji: String) async {
        guard let uid else { return }
        let name = String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        let newProfile = Profile(displayName: name.isEmpty ? "Hiker" : name, emoji: emoji)
        do {
            try db.collection("users").document(uid).setData(from: newProfile)
            let wasNew = profile == nil
            profile = newProfile
            state = .ready
            if wasNew { listenToGroups() }
            pushedToGroups = []
            await pushStatsToAllGroups()
        } catch {
            errorMessage = "Couldn't save your profile: \(error.localizedDescription)"
        }
    }

    // MARK: - Groups

    func createGroup(named rawName: String) async -> TrailGroup? {
        guard let uid else { return nil }
        let name = String(rawName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !name.isEmpty else { return nil }

        let ref = db.collection("groups").document()
        do {
            // Try a few codes in case one is already taken (very unlikely).
            for attempt in 0..<4 {
                let code = Self.makeInviteCode()
                if attempt == 0 {
                    try await ref.setData([
                        "name": name,
                        "ownerId": uid,
                        "memberIds": [uid],
                        "inviteCode": code,
                        "createdAt": FieldValue.serverTimestamp(),
                    ])
                } else {
                    try await ref.updateData(["inviteCode": code])
                }
                do {
                    try await db.collection("invites").document(code).setData([
                        "groupId": ref.documentID,
                        "groupName": name,
                        "createdBy": uid,
                    ])
                    let group = TrailGroup(id: ref.documentID, name: name, ownerId: uid, memberIds: [uid], inviteCode: code)
                    await pushStats(to: group.id)
                    return group
                } catch {
                    if attempt == 3 { throw error }
                }
            }
        } catch {
            errorMessage = "Couldn't start the group: \(error.localizedDescription)"
        }
        return nil
    }

    /// Joins the group with this invite code. Returns the group's name.
    func joinGroup(code rawCode: String) async -> String? {
        guard let uid else { return nil }
        let code = Self.normalize(code: rawCode)
        guard code.count == 6 else {
            errorMessage = "Invite codes have 6 letters and numbers."
            return nil
        }
        do {
            let invite = try await db.collection("invites").document(code).getDocument()
            guard let groupId = invite.get("groupId") as? String else {
                errorMessage = "There's no group with the code \(code). Check it with whoever sent it."
                return nil
            }
            let groupName = invite.get("groupName") as? String ?? "the group"
            if groups.contains(where: { $0.id == groupId }) {
                return groupName
            }
            try await db.collection("groups").document(groupId).updateData([
                "memberIds": FieldValue.arrayUnion([uid]),
            ])
            pushedToGroups.remove(groupId)
            await pushStats(to: groupId)
            return groupName
        } catch {
            errorMessage = "Couldn't join: \(error.localizedDescription)"
            return nil
        }
    }

    func leave(_ group: TrailGroup) async {
        guard let uid else { return }
        let ref = db.collection("groups").document(group.id)
        do {
            try await ref.collection("members").document(uid).delete()
            let others = group.memberIds.filter { $0 != uid }
            if others.isEmpty {
                // Last one out: tidy up the group and its code.
                try? await db.collection("invites").document(group.inviteCode).delete()
                try await ref.delete()
            } else if group.ownerId == uid {
                try await ref.updateData([
                    "memberIds": FieldValue.arrayRemove([uid]),
                    "ownerId": others[0],
                ])
            } else {
                try await ref.updateData(["memberIds": FieldValue.arrayRemove([uid])])
            }
        } catch {
            errorMessage = "Couldn't leave the group: \(error.localizedDescription)"
        }
    }

    /// For the group's owner: take someone out of the group.
    func remove(memberID: String, from group: TrailGroup) async {
        guard group.ownerId == uid, memberID != uid else { return }
        let ref = db.collection("groups").document(group.id)
        do {
            try await ref.collection("members").document(memberID).delete()
            try await ref.updateData(["memberIds": FieldValue.arrayRemove([memberID])])
        } catch {
            errorMessage = "Couldn't remove them: \(error.localizedDescription)"
        }
    }

    func rename(_ group: TrailGroup, to rawName: String) async {
        let name = String(rawName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard group.ownerId == uid, !name.isEmpty else { return }
        do {
            try await db.collection("groups").document(group.id).updateData(["name": name])
        } catch {
            errorMessage = "Couldn't rename the group: \(error.localizedDescription)"
        }
    }

    func group(id: String) -> TrailGroup? { groups.first { $0.id == id } }

    // MARK: - High fives

    func canHighFive(_ memberID: String, in groupId: String) -> Bool {
        !UserDefaults.standard.bool(forKey: highFiveKey(memberID, groupId))
    }

    func sendHighFive(to member: MemberStats, in groupId: String) async {
        guard let uid, let profile, member.uid != uid else { return }
        let highFive = HighFive(from: uid, fromName: profile.displayName, fromEmoji: profile.emoji,
                                to: member.uid, createdAt: Date())
        do {
            try db.collection("groups").document(groupId)
                .collection("highFives").document(highFive.id)
                .setData(from: highFive)
            UserDefaults.standard.set(true, forKey: highFiveKey(member.uid, groupId))
        } catch {
            errorMessage = "Couldn't send the high five: \(error.localizedDescription)"
        }
    }

    /// One high five per person per day, so nobody gets flooded.
    private func highFiveKey(_ memberID: String, _ groupId: String) -> String {
        let day = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        return "highFive-\(groupId)-\(memberID)-\(Int(day))"
    }

    func dismissHighFives() async {
        let seen = pendingHighFives
        pendingHighFives = []
        for item in seen {
            try? await db.collection("groups").document(item.groupId)
                .collection("highFives").document(item.highFive.id).delete()
        }
    }

    // MARK: - Sharing your totals

    /// Your numbers as worked out on this phone.
    struct LocalStats: Equatable {
        var goalMiles: Double
        var yearMiles: Double
        var weekMiles: Double
        var monthMiles: Double
        var sideTrails: [SharedSideTrail]
    }

    /// Call whenever miles or side trails change. Sends the totals to every group you're in.
    func update(dailyMiles: [Date: Double], goalMiles: Int, goals: [CustomGoal]) async {
        let progress = YearProgress(dailyMiles: dailyMiles, goal: Double(goalMiles))
        let stats = LocalStats(
            goalMiles: Double(goalMiles),
            yearMiles: progress.total,
            weekMiles: progress.thisWeek,
            monthMiles: progress.thisMonth,
            sideTrails: goals.map(Self.shared)
        )
        guard stats != localStats else { return }
        localStats = stats
        pushedToGroups = []
        await pushStatsToAllGroups()
    }

    private func pushStatsToAllGroups() async {
        for group in groups where !pushedToGroups.contains(group.id) {
            await pushStats(to: group.id)
        }
    }

    private func pushStats(to groupId: String) async {
        guard let uid, let profile, let local = localStats else { return }
        let now = Date()
        let stats = MemberStats(
            uid: uid,
            displayName: profile.displayName,
            emoji: profile.emoji,
            year: Calendar.current.component(.year, from: now),
            goalMiles: local.goalMiles,
            yearMiles: local.yearMiles,
            weekKey: Period.weekKey(now),
            weekMiles: local.weekMiles,
            monthKey: Period.monthKey(now),
            monthMiles: local.monthMiles,
            sideTrails: local.sideTrails,
            updatedAt: now
        )
        do {
            try db.collection("groups").document(groupId)
                .collection("members").document(uid)
                .setData(from: stats)
            pushedToGroups.insert(groupId)
        } catch {
            // Not worth interrupting anyone; it tries again next time the app opens.
            print("Couldn't share totals with group \(groupId): \(error)")
        }
    }

    private static func shared(_ goal: CustomGoal) -> SharedSideTrail {
        let calendar = Calendar.current
        let now = Date()
        let year = calendar.component(.year, from: now)
        let entries = goal.entries(in: year)
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now
        return SharedSideTrail(
            name: goal.name,
            unit: goal.unit,
            target: goal.target,
            yearTotal: entries.reduce(0) { $0 + $1.amount },
            weekTotal: entries.filter { $0.date >= weekStart }.reduce(0) { $0 + $1.amount },
            monthTotal: entries.filter { $0.date >= monthStart }.reduce(0) { $0 + $1.amount }
        )
    }

    // MARK: - Deleting your account

    /// Removes you from every group, deletes your profile and your sign-in.
    /// Returns false if Apple needs you to sign in again first.
    func deleteAccount() async -> Bool {
        guard let uid, let user = Auth.auth().currentUser else { return false }
        for group in groups {
            await leave(group)
        }
        try? await db.collection("users").document(uid).delete()
        do {
            try await user.delete()
            return true
        } catch let error as NSError where error.code == AuthErrorCode.requiresRecentLogin.rawValue {
            errorMessage = "For your security, please sign out, sign back in, and then delete your account again. Your groups and totals are already removed."
            return false
        } catch {
            errorMessage = "Couldn't delete your account: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - Listening for changes

    private func listenToGroups() {
        guard let uid, groupsListener == nil else { return }
        groupsListener = db.collection("groups")
            .whereField("memberIds", arrayContains: uid)
            .addSnapshotListener { [weak self] snapshot, error in
                let found: [TrailGroup] = snapshot?.documents.compactMap(Self.group(from:)) ?? []
                let failed = error != nil
                Task { @MainActor in
                    guard let self else { return }
                    if failed { return }
                    self.groupsChanged(found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
                }
            }
    }

    private func groupsChanged(_ newGroups: [TrailGroup]) {
        groups = newGroups
        let ids = Set(newGroups.map(\.id))

        for (id, listener) in memberListeners where !ids.contains(id) {
            listener.remove()
            memberListeners[id] = nil
            members[id] = nil
        }
        for (id, listener) in highFiveListeners where !ids.contains(id) {
            listener.remove()
            highFiveListeners[id] = nil
        }
        pendingHighFives.removeAll { !ids.contains($0.groupId) }
        pushedToGroups.formIntersection(ids)

        for id in ids where memberListeners[id] == nil {
            listenToMembers(of: id)
        }
        for id in ids where highFiveListeners[id] == nil {
            listenToHighFives(in: id)
        }
        Task { await pushStatsToAllGroups() }
    }

    private func listenToMembers(of groupId: String) {
        memberListeners[groupId] = db.collection("groups").document(groupId).collection("members")
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                let stats = snapshot.documents.compactMap { try? $0.data(as: MemberStats.self) }
                Task { @MainActor in self?.members[groupId] = stats }
            }
    }

    private func listenToHighFives(in groupId: String) {
        guard let uid else { return }
        highFiveListeners[groupId] = db.collection("groups").document(groupId).collection("highFives")
            .whereField("to", isEqualTo: uid)
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                let received = snapshot.documents.compactMap { try? $0.data(as: HighFive.self) }
                Task { @MainActor in
                    guard let self else { return }
                    let known = Set(self.pendingHighFives.map(\.highFive.id))
                    for highFive in received where !known.contains(highFive.id) {
                        self.pendingHighFives.append(PendingHighFive(groupId: groupId, highFive: highFive))
                    }
                }
            }
    }

    private func stopListening() {
        groupsListener?.remove()
        groupsListener = nil
        memberListeners.values.forEach { $0.remove() }
        memberListeners = [:]
        highFiveListeners.values.forEach { $0.remove() }
        highFiveListeners = [:]
    }

    // MARK: - Helpers

    private nonisolated static func group(from doc: QueryDocumentSnapshot) -> TrailGroup? {
        let data = doc.data()
        guard let name = data["name"] as? String,
              let ownerId = data["ownerId"] as? String,
              let memberIds = data["memberIds"] as? [String] else { return nil }
        return TrailGroup(id: doc.documentID, name: name, ownerId: ownerId,
                          memberIds: memberIds, inviteCode: data["inviteCode"] as? String ?? "")
    }

    /// No 0/O or 1/I/L, so codes are easy to read out loud.
    private static let codeLetters = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    private static func makeInviteCode() -> String {
        String((0..<6).map { _ in codeLetters.randomElement()! })
    }

    static func normalize(code: String) -> String {
        code.uppercased().filter { $0.isLetter || $0.isNumber }
    }
}

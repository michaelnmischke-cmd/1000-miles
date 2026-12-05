import SwiftUI

/// Works out who's on a group's trail for miles or a side trail.
struct GroupBoard {
    let members: [MemberStats]
    let myUID: String?

    /// Miles, plus every side trail anyone in the group has (matched by name).
    var kinds: [TrailKind] {
        var seen: Set<String> = []
        var result: [TrailKind] = [.miles]
        for member in members.sorted(by: { $0.uid == myUID && $1.uid != myUID }) {
            for trail in member.sideTrails where !seen.contains(trail.matchKey) {
                seen.insert(trail.matchKey)
                result.append(.sideTrail(key: trail.matchKey, name: trail.name))
            }
        }
        return result
    }

    /// Highest first.
    func standings(for kind: TrailKind, period: Period) -> [TrailStanding] {
        members
            .compactMap { $0.standing(for: kind, period: period, myUID: myUID) }
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.displayName < $1.displayName }
    }

    /// People in the group who don't have this side trail.
    func missing(from kind: TrailKind) -> [MemberStats] {
        members.filter { $0.standing(for: kind, period: .year, myUID: myUID) == nil }
    }

    /// Everyone but you, placed by how far along their own yearly goal they are.
    func hikers(for kind: TrailKind) -> [TrailHiker] {
        standings(for: kind, period: .year)
            .filter { !$0.isMe }
            .map { TrailHiker(id: $0.uid, name: $0.displayName, emoji: $0.emoji, fraction: $0.yearFraction) }
    }

    func me(for kind: TrailKind) -> TrailStanding? {
        standings(for: kind, period: .year).first { $0.isMe }
    }
}

/// One group: everyone on the trail, a leaderboard, invites and high fives.
struct GroupScreen: View {
    let groupId: String

    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var kind: TrailKind = .miles
    @State private var period: Period = .week
    @State private var showingInvite = false
    @State private var showingMembers = false
    @State private var confirmingLeave = false

    private var group: TrailGroup? { social.group(id: groupId) }
    private var board: GroupBoard { GroupBoard(members: social.members[groupId] ?? [], myUID: social.uid) }

    var body: some View {
        ScrollView {
            if let group {
                content(group)
            }
        }
        .background {
            ZStack {
                Theme.paper
                TopoBackground()
            }
            .ignoresSafeArea()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let group { menu(group) }
            }
        }
        .onChange(of: group == nil) { _, gone in
            if gone { dismiss() }
        }
    }

    @ViewBuilder
    private func content(_ group: TrailGroup) -> some View {
        let standings = board.standings(for: kind, period: period)
        let me = board.me(for: kind)

        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow("\(eyebrowPeriod) on the trail")
                Text(group.name.uppercased())
                    .font(Theme.display(40))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }

            if board.kinds.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(board.kinds) { option in
                            Pill(title: option.title, selected: option == kind) { kind = option }
                        }
                    }
                }
            }

            TrailMap(
                fraction: me?.yearFraction ?? 0,
                milestones: [(0.25, "25%"), (0.5, "50%"), (0.75, "75%"), (1, "TOP")],
                youLabel: me.map { "You · \($0.yearFraction.percentText)" },
                hikers: board.hikers(for: kind),
                showsYou: me != nil
            )
            .id(kind)
            .frame(height: 230)
            .padding(.top, 14)

            Text("Everyone is placed by how far along their own \(kind == .miles ? "yearly goal" : "\(kind.title.lowercased()) goal") they are.")
                .font(.caption)
                .foregroundStyle(Theme.inkMuted)

            HStack(spacing: 8) {
                ForEach(Period.allCases) { option in
                    Pill(title: option.title, selected: option == period) { period = option }
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(standings.enumerated()), id: \.element.id) { index, standing in
                    row(rank: index + 1, standing: standing)
                }
            }

            let missing = board.missing(from: kind)
            if !missing.isEmpty {
                Text("Not on this trail yet: \(missing.map(\.displayName).joined(separator: ", ")). They can add a side trail called \"\(kind.title)\" to join in.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkMuted)
            }

            if group.memberIds.count == 1 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("It's just you so far")
                        .font(.headline)
                    Text("Send your code to family so they show up on the trail.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkMuted)
                    ShareLink(item: InviteText.message(for: group)) {
                        Label("Invite with code \(group.inviteCode)", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .card()
            }

            ChallengesSection(group: group, kinds: board.kinds)
            FeedSection(group: group)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .sheet(isPresented: $showingMembers) {
            MembersSheet(group: group, members: board.members)
        }
        .confirmationDialog("Leave \(group.name)?", isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("Leave group", role: .destructive) {
                Task { await social.leave(group) }
            }
        } message: {
            Text("You'll disappear from everyone's trail. You can join again with the code.")
        }
    }

    private var eyebrowPeriod: String {
        switch period {
        case .week: "This week"
        case .month: "This month"
        case .year: "This year"
        }
    }

    private func row(rank: Int, standing: TrailStanding) -> some View {
        HStack(spacing: 10) {
            Text("\(rank)")
                .font(Theme.display(22))
                .monospacedDigit()
                .foregroundStyle(standing.isMe ? Theme.trail : Theme.inkMuted)
                .frame(width: 26, alignment: .leading)
            HikerBadge(emoji: standing.emoji, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(standing.isMe ? "\(standing.displayName) (you)" : standing.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                if !standing.isMe {
                    highFiveButton(standing)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(standing.amountText)
                    .font(Theme.display(22))
                    .monospacedDigit()
                    .foregroundStyle(standing.isMe ? Theme.trail : Theme.ink)
                Text(standing.unit.uppercased())
                    .font(.system(size: 8, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { DashedRule() }
    }

    @ViewBuilder
    private func highFiveButton(_ standing: TrailStanding) -> some View {
        if social.canHighFive(standing.uid, in: groupId) {
            Button {
                guard let member = board.members.first(where: { $0.uid == standing.uid }) else { return }
                Task { await social.sendHighFive(to: member, in: groupId) }
            } label: {
                Text("HIGH FIVE")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Theme.forest)
            }
            .buttonStyle(.plain)
        } else {
            Text("HIGH FIVED 🙌")
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(Theme.inkMuted)
        }
    }

    private func menu(_ group: TrailGroup) -> some View {
        Menu {
            ShareLink(item: InviteText.message(for: group)) {
                Label("Invite (code \(group.inviteCode))", systemImage: "square.and.arrow.up")
            }
            Button {
                showingMembers = true
            } label: {
                Label("Members", systemImage: "person.3")
            }
            Button(role: .destructive) {
                confirmingLeave = true
            } label: {
                Label("Leave group", systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
    }
}

/// Selectable capsule, like the Week / Month / Year switch.
struct Pill: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .foregroundStyle(selected ? Theme.paper : Theme.ink)
                .background(selected ? Theme.ink : .clear, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Everyone in the group. The owner can rename the group and remove people.
private struct MembersSheet: View {
    let group: TrailGroup
    let members: [MemberStats]

    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""

    private var isOwner: Bool { group.ownerId == social.uid }

    var body: some View {
        NavigationStack {
            List {
                if isOwner {
                    Section("Group name") {
                        TextField("Group name", text: $newName)
                            .onSubmit { Task { await social.rename(group, to: newName) } }
                    }
                }
                Section {
                    ForEach(members.sorted { $0.displayName < $1.displayName }) { member in
                        HStack {
                            Text(member.emoji)
                            Text(member.displayName)
                            Spacer()
                            if member.uid == group.ownerId {
                                Text("Started the group")
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkMuted)
                            }
                        }
                        .swipeActions {
                            if isOwner && member.uid != social.uid {
                                Button("Remove", role: .destructive) {
                                    Task { await social.remove(memberID: member.uid, from: group) }
                                }
                            }
                        }
                    }
                } header: {
                    Text("\(group.memberIds.count) hikers")
                } footer: {
                    Text(isOwner
                         ? "Swipe left on someone to remove them. Invite code: \(group.inviteCode)"
                         : "Invite code: \(group.inviteCode)")
                }
            }
            .navigationTitle("Members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if isOwner && newName != group.name {
                            Task { await social.rename(group, to: newName) }
                        }
                        dismiss()
                    }
                }
            }
            .onAppear { newName = group.name }
        }
    }
}

extension Double {
    /// 0.42 -> "42%"
    var percentText: String { "\(Int((self * 100).rounded(.down)))%" }
}

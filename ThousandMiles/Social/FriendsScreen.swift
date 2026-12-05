import SwiftUI
import AuthenticationServices

/// The Friends tab: sign in, then your groups.
struct FriendsScreen: View {
    @Environment(SocialStore.self) private var social

    var body: some View {
        NavigationStack {
            Group {
                switch social.state {
                case .notSetUp:
                    ContentUnavailableView(
                        "Friends aren't switched on yet",
                        systemImage: "person.2.fill",
                        description: Text("This copy of the app is missing its Firebase settings file. Follow docs/social-setup.md to add it.")
                    )
                case .loading:
                    ProgressView()
                case .signedOut:
                    SignInView()
                case .needsProfile:
                    ProfileSetupView()
                case .ready:
                    GroupsListView()
                }
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                ZStack {
                    Theme.paper
                    TopoBackground()
                }
                .ignoresSafeArea()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { social.errorMessage != nil },
            set: { if !$0 { social.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(social.errorMessage ?? "")
        }
    }
}

// MARK: - Sign in

private struct SignInView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Eyebrow("Trail party")
            Text("HIKE IT TOGETHER")
                .font(Theme.display(44))
            Text("Start a group with family or friends and everyone shows up on your trail. Compare miles and side trails like pull-ups, and send high fives.")
                .font(.body)
                .foregroundStyle(Theme.inkMuted)

            VStack(alignment: .leading, spacing: 10) {
                bullet("figure.walk", "Only your totals are shared, never your Health data.")
                bullet("lock.fill", "Only people in your groups can see you.")
                bullet("person.badge.key.fill", "Sign in with Apple. Your email can stay hidden.")
            }
            .padding(.vertical, 6)

            SignInWithAppleButton(.signIn) { request in
                social.prepare(request)
            } onCompletion: { result in
                Task { await social.finishSignIn(result) }
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 50)
            .clipShape(Capsule())
            Spacer()
        }
        .padding(24)
    }

    private func bullet(_ icon: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: icon).foregroundStyle(Theme.trail)
        }
    }
}

// MARK: - Groups

private struct GroupsListView: View {
    @Environment(SocialStore.self) private var social
    @State private var showingCreate = false
    @State private var showingJoin = false
    @State private var showingProfile = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Eyebrow("Your groups")
                        Text("TRAIL PARTY")
                            .font(Theme.display(40))
                    }
                    Spacer()
                    Button {
                        showingProfile = true
                    } label: {
                        HikerBadge(emoji: social.profile?.emoji ?? "🥾", size: 40)
                    }
                    .accessibilityLabel("Edit your profile")
                }
                .padding(.top, 8)

                HighFiveBanner()

                if social.groups.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No groups yet")
                            .font(.headline)
                        Text("Start a group and send the code to your family, or type in a code someone sent you.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkMuted)
                    }
                    .card()
                } else {
                    VStack(spacing: 0) {
                        ForEach(social.groups) { group in
                            NavigationLink(value: group.id) {
                                GroupRow(group: group, members: social.members[group.id] ?? [])
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 10) {
                    actionButton("Start a group", icon: "plus", filled: true) { showingCreate = true }
                    actionButton("Join with code", icon: "ticket", filled: false) { showingJoin = true }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .navigationDestination(for: String.self) { groupId in
            GroupScreen(groupId: groupId)
        }
        .sheet(isPresented: $showingCreate) { CreateGroupSheet() }
        .sheet(isPresented: $showingJoin) { JoinGroupSheet() }
        .sheet(isPresented: $showingProfile) { ProfileSetupView(isEditing: true) }
    }

    private func actionButton(_ title: String, icon: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(filled ? .white : Theme.ink)
                .background(filled ? Theme.trail : .clear, in: Capsule())
                .overlay(Capsule().strokeBorder(filled ? .clear : Theme.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

private struct GroupRow: View {
    let group: TrailGroup
    let members: [MemberStats]

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(group.name)
                    .font(.headline)
                Text(group.memberIds.count == 1 ? "Just you so far" : "\(group.memberIds.count) hikers")
                    .font(.caption)
                    .foregroundStyle(Theme.inkMuted)
            }
            Spacer()
            HStack(spacing: -6) {
                ForEach(members.prefix(5)) { member in
                    HikerBadge(emoji: member.emoji, size: 26)
                }
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkMuted)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { DashedRule() }
    }
}

/// "🦊 Mom sent you a high five!" Shown on the Friends tab and the Progress screen.
struct HighFiveBanner: View {
    @Environment(SocialStore.self) private var social

    var body: some View {
        if !social.pendingHighFives.isEmpty {
            let fives = social.pendingHighFives.map(\.highFive)
            HStack(spacing: 12) {
                Text("🙌").font(.system(size: 30))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(fives))
                        .font(.subheadline.weight(.bold))
                    Text(fives.map(\.fromEmoji).joined(separator: " "))
                        .font(.caption)
                }
                Spacer()
                Button("Thanks!") {
                    Task { await social.dismissHighFives() }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.forest)
            }
            .padding(14)
            .background(Theme.forest.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func title(_ fives: [HighFive]) -> String {
        let names = Array(Set(fives.map(\.fromName))).sorted()
        switch names.count {
        case 1: return "\(names[0]) sent you a high five!"
        case 2: return "\(names[0]) and \(names[1]) sent you high fives!"
        default: return "\(names.count) people sent you high fives!"
        }
    }
}

// MARK: - Create and join

private struct CreateGroupSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var working = false
    @State private var created: TrailGroup?

    var body: some View {
        NavigationStack {
            Form {
                if let created {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Your invite code")
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkMuted)
                            Text(created.inviteCode)
                                .font(Theme.display(48))
                                .tracking(4)
                                .textSelection(.enabled)
                            Text("Send this to your family. They open 1000 Miles, tap Friends, then Join with code.")
                                .font(.footnote)
                                .foregroundStyle(Theme.inkMuted)
                        }
                        .padding(.vertical, 6)
                        ShareLink(item: InviteText.message(for: created)) {
                            Label("Send the invite", systemImage: "square.and.arrow.up")
                        }
                    }
                } else {
                    Section {
                        TextField("Group name, like Mischke family", text: $name)
                    } footer: {
                        Text("You'll get a code to send to everyone you want in the group.")
                    }
                }
            }
            .navigationTitle(created == nil ? "Start a group" : "Group started")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if created == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Start") {
                            working = true
                            Task {
                                created = await social.createGroup(named: name)
                                working = false
                            }
                        }
                        .disabled(working || name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct JoinGroupSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var working = false
    @State private var joinedName: String?

    var body: some View {
        NavigationStack {
            Form {
                if let joinedName {
                    Section {
                        Label("You're in \(joinedName)!", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Theme.forest)
                    }
                } else {
                    Section {
                        TextField("6-letter code", text: $code)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .font(Theme.display(32))
                            .onChange(of: code) { _, newValue in
                                let cleaned = String(SocialStore.normalize(code: newValue).prefix(6))
                                if cleaned != newValue { code = cleaned }
                            }
                    } footer: {
                        Text("Ask whoever started the group for their code. It's in their group screen under Invite.")
                    }
                }
            }
            .navigationTitle("Join a group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if joinedName == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Join") {
                            working = true
                            Task {
                                joinedName = await social.joinGroup(code: code)
                                working = false
                            }
                        }
                        .disabled(working || code.count != 6)
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

enum InviteText {
    static func message(for group: TrailGroup) -> String {
        "Join \(group.name) on 1000 Miles! Open the app, tap Friends, then Join with code, and enter \(group.inviteCode)."
    }
}

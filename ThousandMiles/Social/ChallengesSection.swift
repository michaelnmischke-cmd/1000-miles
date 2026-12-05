import SwiftUI

/// A group's mini-races: what's running, what's next, and recent winners.
struct ChallengesSection: View {
    let group: TrailGroup
    let kinds: [TrailKind]

    @Environment(SocialStore.self) private var social
    @State private var showingNew = false

    private var challenges: [Challenge] { social.challenges[group.id] ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Eyebrow("Challenges")
                Spacer()
                Button {
                    showingNew = true
                } label: {
                    Label("New", systemImage: "flag.checkered")
                        .font(.system(size: 12, weight: .bold))
                        .textCase(.uppercase)
                }
                .foregroundStyle(Theme.trail)
            }

            if challenges.isEmpty {
                Text("Race each other for a weekend, a week or a month. Miles or any side trail, like pull-ups.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkMuted)
            } else {
                ForEach(challenges) { challenge in
                    ChallengeCard(challenge: challenge, group: group)
                }
            }
        }
        .card()
        .sheet(isPresented: $showingNew) {
            NewChallengeSheet(group: group, kinds: kinds)
        }
    }
}

private struct ChallengeCard: View {
    let challenge: Challenge
    let group: TrailGroup

    @Environment(SocialStore.self) private var social
    @State private var confirmingCancel = false

    private var standings: [TrailStanding] { social.standings(for: challenge, in: group.id) }
    private var canCancel: Bool { challenge.createdBy == social.uid || group.ownerId == social.uid }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.title.uppercased())
                        .font(Theme.display(22, weight: .heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(challenge.dateText) · started by \(challenge.createdByName)")
                        .font(.caption2)
                        .opacity(0.8)
                }
                Spacer()
                Text(challenge.statusText().uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(challenge.hasEnded() ? Theme.signText : Theme.blaze)
            }

            if challenge.isUpcoming() {
                Text("Everyone in \(group.name) is in automatically.")
                    .font(.caption)
                    .opacity(0.85)
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(standings.enumerated()), id: \.element.id) { index, standing in
                        HStack(spacing: 8) {
                            Text(place(index, finished: challenge.hasEnded(), amount: standing.amount))
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 26, alignment: .leading)
                            Text(standing.emoji)
                            Text(standing.isMe ? "\(standing.displayName) (you)" : standing.displayName)
                                .font(.subheadline.weight(standing.isMe ? .bold : .regular))
                                .lineLimit(1)
                            Spacer()
                            Text("\(standing.amountText) \(standing.unit)")
                                .font(Theme.display(18, weight: .heavy))
                                .monospacedDigit()
                                .foregroundStyle(standing.isMe ? Theme.blaze : Theme.signText)
                        }
                    }
                }
                if !challenge.isMiles, !social.hasSideTrail(key: challenge.trailKey) {
                    Text("Add a side trail named \"\(challenge.unit.capitalized)\" on the Progress screen to count yours.")
                        .font(.caption2)
                        .opacity(0.85)
                }
            }
        }
        .signPlate()
        .contextMenu {
            if canCancel && !challenge.hasEnded() {
                Button("Cancel challenge", systemImage: "xmark", role: .destructive) {
                    confirmingCancel = true
                }
            }
        }
        .confirmationDialog("Cancel \(challenge.title)?", isPresented: $confirmingCancel, titleVisibility: .visible) {
            Button("Cancel challenge", role: .destructive) {
                Task { await social.cancel(challenge, in: group.id) }
            }
        }
    }

    /// 🥇🥈🥉 for the top three once anyone has a score, then 4., 5. ...
    private func place(_ index: Int, finished: Bool, amount: Double) -> String {
        guard amount > 0 else { return "–" }
        switch index {
        case 0: return finished ? "🏆" : "🥇"
        case 1: return "🥈"
        case 2: return "🥉"
        default: return "\(index + 1)."
        }
    }
}

private struct NewChallengeSheet: View {
    let group: TrailGroup
    let kinds: [TrailKind]

    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var kind: TrailKind = .miles
    @State private var length: ChallengeLength = .weekend
    @State private var title = ""
    @State private var working = false

    var body: some View {
        NavigationStack {
            Form {
                Section("What") {
                    Picker("Count", selection: $kind) {
                        ForEach(kinds) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }
                Section {
                    Picker("When", selection: $length) {
                        ForEach(ChallengeLength.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("When")
                } footer: {
                    let dates = length.dates()
                    let preview = Challenge(title: "", trailKey: "", unit: "", start: dates.start, end: dates.end,
                                            createdBy: "", createdByName: "", createdAt: Date())
                    Text(preview.dateText)
                }
                Section {
                    TextField(length.defaultTitle(for: kind), text: $title)
                } header: {
                    Text("Name (optional)")
                } footer: {
                    Text("Everyone in \(group.name) is in automatically, and it shows up in the group's cheers.")
                }
            }
            .navigationTitle("New challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        working = true
                        Task {
                            let ok = await social.startChallenge(in: group.id, kind: kind, length: length, title: title)
                            working = false
                            if ok { dismiss() }
                        }
                    }
                    .disabled(working)
                }
            }
        }
    }
}

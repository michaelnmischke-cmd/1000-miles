import SwiftUI

/// A group's cheers: quick messages with emoji reactions.
struct FeedSection: View {
    let group: TrailGroup

    @Environment(SocialStore.self) private var social
    @State private var draft = ""
    @FocusState private var typing: Bool

    private var items: [FeedItem] { social.feed[group.id] ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Cheers")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FeedItem.quickCheers, id: \.self) { cheer in
                        Button {
                            Task { await social.postCheer(cheer, in: group.id) }
                        } label: {
                            Text(cheer)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Say something to \(group.name)", text: $draft, axis: .vertical)
                    .lineLimit(1...3)
                    .focused($typing)
                    .padding(10)
                    .background(Theme.track.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Button {
                    let text = draft
                    draft = ""
                    typing = false
                    Task { await social.postCheer(text, in: group.id) }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Theme.trail)
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Post")
            }

            if items.isEmpty {
                Text("No cheers yet. Be the first!")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkMuted)
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        FeedRow(item: item, groupId: group.id, canDelete: item.from == social.uid || group.ownerId == social.uid)
                    }
                }
            }
        }
        .card()
    }
}

private struct FeedRow: View {
    let item: FeedItem
    let groupId: String
    let canDelete: Bool

    @Environment(SocialStore.self) private var social

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            HikerBadge(emoji: item.fromEmoji, size: 32)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(item.fromName)
                        .font(.subheadline.weight(.bold))
                    Text(item.createdAt, format: .relative(presentation: .named))
                        .font(.caption2)
                        .foregroundStyle(Theme.inkMuted)
                }
                Text(item.text)
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    ForEach(FeedItem.reactionChoices, id: \.self) { emoji in
                        reactionButton(emoji)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { DashedRule() }
        .contextMenu {
            if canDelete {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    Task { await social.delete(item, in: groupId) }
                }
            }
        }
    }

    private func reactionButton(_ emoji: String) -> some View {
        let people = item.reactions[emoji] ?? []
        let mine = social.uid.map { people.contains($0) } ?? false
        return Button {
            Task { await social.toggleReaction(emoji, on: item, in: groupId) }
        } label: {
            HStack(spacing: 2) {
                Text(emoji).font(.system(size: 13))
                if !people.isEmpty {
                    Text("\(people.count)")
                        .font(.system(size: 11, weight: .bold))
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(mine ? Theme.forest.opacity(0.2) : Theme.track.opacity(people.isEmpty ? 0.25 : 0.5), in: Capsule())
            .overlay(Capsule().strokeBorder(mine ? Theme.forest : .clear, lineWidth: 1))
            .opacity(people.isEmpty ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(emoji) \(people.count)")
    }
}

import SwiftUI

/// Pick the name and emoji your group sees. Used right after signing in, and from Settings.
struct ProfileSetupView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss

    /// True when opened from Settings or the Friends tab to change an existing profile.
    var isEditing = false

    @State private var name = ""
    @State private var emoji = "🥾"
    @State private var saving = false

    static let emojis = [
        "🥾", "🏃", "🚶", "⛰️", "🌲", "🦊", "🐻", "🐢", "🐇", "🦌", "🐺", "🦉",
        "🐿️", "🦅", "🐝", "🐌", "🦄", "🐶", "🐱", "🐸", "🐧", "🌻", "☀️", "⭐️",
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(isEditing ? "Your trail name" : "One last thing")
                    Text(isEditing ? "EDIT PROFILE" : "PICK A TRAIL NAME")
                        .font(Theme.display(40))
                        .foregroundStyle(Theme.ink)
                    Text("This is how you show up on your group's trail. Only people in your groups can see it.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkMuted)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow("Name")
                    TextField("First name or nickname", text: $name)
                        .textContentType(.givenName)
                        .font(.title3.weight(.semibold))
                        .padding(12)
                        .background(Theme.track.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow("Emoji")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(Self.emojis, id: \.self) { option in
                            Button {
                                emoji = option
                            } label: {
                                Text(option)
                                    .font(.system(size: 28))
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(option == emoji ? Theme.trail.opacity(0.18) : Theme.track.opacity(0.35))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(option == emoji ? Theme.trail : .clear, lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option)
                            .accessibilityAddTraits(option == emoji ? .isSelected : [])
                        }
                    }
                }

                Button {
                    saving = true
                    Task {
                        await social.saveProfile(displayName: name, emoji: emoji)
                        saving = false
                        if isEditing { dismiss() }
                    }
                } label: {
                    Text(isEditing ? "Save" : "Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.white)
                        .background(Theme.trail, in: Capsule())
                }
                .disabled(saving || name.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
            }
            .padding(20)
        }
        .background {
            ZStack {
                Theme.paper
                TopoBackground()
            }
            .ignoresSafeArea()
        }
        .onAppear {
            if let profile = social.profile {
                name = profile.displayName
                emoji = profile.emoji
            } else if name.isEmpty {
                name = social.suggestedName
            }
        }
    }
}

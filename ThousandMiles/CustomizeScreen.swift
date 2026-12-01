import SwiftUI

/// Settings > Customize: pick the app and widget colors and the details of the trail picture.
/// Every change shows up right away in the preview at the top and across the app.
struct CustomizeScreen: View {
    @Bindable private var look = Customization.shared
    @State private var confirmingReset = false

    var body: some View {
        Form {
            Section {
                preview
                    .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                    .listRowBackground(Theme.paper)
            }

            Section {
                ForEach(ColorPalette.allCases) { palette in
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { look.palette = palette }
                    } label: {
                        PaletteRow(palette: palette, isSelected: look.palette == palette)
                    }
                    .buttonStyle(.plain)
                }
                Picker("Light or dark", selection: $look.appearance) {
                    ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Colors")
            } footer: {
                Text("Colors apply to the whole app and to your home screen widgets. Widgets follow your iPhone's light or dark setting.")
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Numbers and titles")
                    HStack(spacing: 6) {
                        ForEach(NumberFont.allCases) { font in
                            FontChoice(font: font, isSelected: look.numberFont == font) {
                                look.numberFont = font
                            }
                        }
                    }
                }
                .padding(.vertical, 4)

                Picker("Background", selection: $look.mapBackground) {
                    ForEach(MapBackground.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Type and background")
            }

            Section {
                AppIconPicker()
                    .padding(.vertical, 6)
            } header: {
                Text("App icon")
            } footer: {
                Text("Your iPhone will show a short note that the icon changed.")
            }

            Section {
                Picker("Picture", selection: $look.backdrop.animation()) {
                    ForEach(SceneBackdrop.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                if look.backdrop == .mountain {
                    Picker("Mountain", selection: $look.mountain) {
                        ForEach(MountainStyle.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Sky", selection: $look.sky) {
                        ForEach(SkyTime.allCases) { sky in
                            Label(sky.title, systemImage: sky.symbol).tag(sky)
                        }
                    }
                    Toggle("Pine trees", isOn: $look.showsTrees)
                    Toggle("Clouds", isOn: $look.showsClouds)
                }
            } header: {
                Text("Scene")
            } footer: {
                if look.backdrop == .mountain && look.sky == .auto {
                    Text("Match the clock shows sunrise, daytime, sunset or a starry night depending on the time of day.")
                }
            }

            Section("Trail") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("You are here")
                    IconChoices(options: TrailMarker.allCases, selection: $look.marker) { marker in
                        marker.symbol ?? "circle.fill"
                    } title: { $0.title }
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Summit")
                    IconChoices(options: SummitMarker.allCases, selection: $look.summit) { $0.symbol } title: { $0.title }
                }
                .padding(.vertical, 4)

                Picker("Trail line", selection: $look.trailWidth) {
                    ForEach(TrailWidth.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                Toggle("Milestone signs", isOn: $look.showsSigns)
            }

            Section {
                Text("Long-press a 1000 Miles widget on your Home Screen, tap Edit Widget, then pick a Style: Classic trail, Progress ring, Big number or Mountain. Each widget can have its own style.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            } header: {
                Text("Widget styles")
            }

            Section {
                Button("Back to the original look", role: .destructive) { confirmingReset = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background {
            ZStack {
                Theme.paper
                TopoBackground()
            }
            .ignoresSafeArea()
        }
        .navigationTitle("Customize")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Go back to the original Trailhead colors and trail?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { withAnimation { look.reset() } }
        }
    }

    /// The trail at 62% with milestone signs, drawn with the current choices.
    private var preview: some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow("Preview")
            Text("MILE 620")
                .font(Theme.display(34))
                .foregroundStyle(Theme.ink)
            TrailMap(
                fraction: 0.62,
                milestones: [(0.1, "100"), (0.25, "250"), (0.5, "500"), (0.75, "750"), (1, "1000")],
                youLabel: "You · 620.0",
                animated: false
            )
            .frame(height: 170)
            .padding(.top, look.backdrop == .mountain ? 34 : 14)
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
    }
}

/// A button showing "847" in one of the number fonts.
private struct FontChoice: View {
    let font: NumberFont
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text("847")
                    .font(font.font(size: 26, weight: .black))
                    .foregroundStyle(isSelected ? .white : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(isSelected ? Theme.trail : Theme.track, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text(font.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isSelected ? Theme.ink : Theme.inkMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(font.title) font")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The app icon in each color scheme. Trailhead is the main icon; the others are
/// alternate icons in Assets (AppIcon-Glacier and so on).
private struct AppIconPicker: View {
    @State private var current: String? = UIApplication.shared.alternateIconName

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 14) {
            ForEach(ColorPalette.allCases) { palette in
                let name: String? = palette == .trailhead ? nil : "AppIcon-\(palette.title)"
                let isSelected = current == name
                Button {
                    choose(name)
                } label: {
                    VStack(spacing: 5) {
                        Image("IconPreview-\(palette.title)")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 60, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 13.5, style: .continuous))
                            .padding(3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(isSelected ? Theme.trail : .clear, lineWidth: 2.5)
                            )
                        Text(palette.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isSelected ? Theme.ink : Theme.inkMuted)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(palette.title) icon")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func choose(_ name: String?) {
        Task { @MainActor in
            guard UIApplication.shared.supportsAlternateIcons, name != UIApplication.shared.alternateIconName else { return }
            do {
                try await UIApplication.shared.setAlternateIconName(name)
                current = name
            } catch {
                current = UIApplication.shared.alternateIconName
            }
        }
    }
}

/// One color scheme in the list: four swatches, its name, and a check when chosen.
private struct PaletteRow: View {
    let palette: ColorPalette
    let isSelected: Bool

    var body: some View {
        let c = palette.colors
        HStack(spacing: 12) {
            HStack(spacing: -6) {
                ForEach(Array([c.paper, c.trail, c.forest, c.signWood].enumerated()), id: \.offset) { _, color in
                    Circle()
                        .fill(color)
                        .frame(width: 24, height: 24)
                        .overlay(Circle().strokeBorder(Theme.ink.opacity(0.25), lineWidth: 1))
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(palette.title).font(.body.weight(.semibold))
                Text(palette.subtitle).font(.caption).foregroundStyle(Theme.inkMuted)
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.trail)
            }
        }
        .foregroundStyle(Theme.ink)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A row of round icon buttons with a label under each, for picking one option.
private struct IconChoices<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let symbol: (Option) -> String
    let title: (Option) -> String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: symbol(option))
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 40, height: 40)
                            .foregroundStyle(isSelected ? .white : Theme.ink)
                            .background(isSelected ? Theme.trail : Theme.track, in: Circle())
                        Text(title(option))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isSelected ? Theme.ink : Theme.inkMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

#Preview {
    NavigationStack { CustomizeScreen() }
}

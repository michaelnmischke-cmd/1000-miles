import SwiftUI

struct SettingsScreen: View {
    @AppStorage(SettingsKeys.goalMiles) private var goalMiles = 1000
    @Environment(\.openURL) private var openURL
    @Environment(SocialStore.self) private var social
    @State private var showingProfile = false
    @State private var confirmingDelete = false

    private let presets = [500, 1000, 1500, 2000]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        CustomizeScreen()
                    } label: {
                        Label("Customize the look", systemImage: "paintpalette.fill")
                    }
                } footer: {
                    Text("Colors, fonts, app icon, background, and the mountain, sky and markers on your trail.")
                }

                Section {
                    Picker("Quick pick", selection: $goalMiles) {
                        ForEach(presets, id: \.self) { miles in
                            Text("\(miles)").tag(miles)
                        }
                        if !presets.contains(goalMiles) {
                            Text("\(goalMiles)").tag(goalMiles)
                        }
                    }
                    .pickerStyle(.segmented)

                    Stepper(value: $goalMiles, in: 100...5000, step: 50) {
                        HStack {
                            Text("Yearly goal")
                            Spacer()
                            Text("\(goalMiles) mi")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Theme.trail)
                        }
                    }
                } header: {
                    Text("Goal")
                } footer: {
                    Text("Your goal runs January 1 to December 31, so everyone's year lines up.")
                }

                RemindersSection()

                Section {
                    NavigationLink {
                        StepSourcesScreen()
                    } label: {
                        Label("Step sources", systemImage: "figure.walk.motion")
                    }
                    Button("Open the Health app") {
                        if let url = URL(string: "x-apple-health://") { openURL(url) }
                    }
                } header: {
                    Text("Where your miles come from")
                } footer: {
                    Text("1000 Miles reads Walking + Running Distance and Steps from Apple Health, so WHOOP, Garmin, Oura and other trackers count once they're connected to Health. Fitbit connects directly. To change Health access, open Health, tap your profile picture, then Apps > 1000 Miles.")
                }

                if social.state == .ready || social.state == .needsProfile {
                    Section {
                        if let profile = social.profile {
                            Button {
                                showingProfile = true
                            } label: {
                                LabeledContent("Trail name", value: "\(profile.emoji) \(profile.displayName)")
                            }
                            .foregroundStyle(Theme.ink)
                        }
                        Button("Sign out") { social.signOut() }
                        Button("Delete account", role: .destructive) { confirmingDelete = true }
                    } header: {
                        Text("Account")
                    } footer: {
                        Text("Deleting your account removes you from every group and erases your shared totals. Your Health data and side trails stay on this iPhone.")
                    }
                }

                Section("About") {
                    NavigationLink {
                        FeedbackScreen()
                    } label: {
                        Label("Send feedback", systemImage: "envelope")
                    }
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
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
            .navigationTitle("Settings")
            .sheet(isPresented: $showingProfile) { ProfileSetupView(isEditing: true) }
            .confirmationDialog("Delete your account?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) {
                    Task { _ = await social.deleteAccount() }
                }
            } message: {
                Text("This can't be undone.")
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
}

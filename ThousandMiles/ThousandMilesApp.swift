import SwiftUI
import UIKit
import UserNotifications

@main
struct ThousandMilesApp: App {
    @State private var health = HealthStore()
    @State private var goals = GoalsStore()

    init() {
        // Show reminders as banners even while the app is open.
        UNUserNotificationCenter.current().delegate = ReminderPresenter.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(health)
                .environment(goals)
        }
    }
}

/// Shows the welcome screen until the user has connected Apple Health,
/// then the main tabs. Refreshes miles whenever the app comes to the front.
struct RootView: View {
    @Environment(HealthStore.self) private var health
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKeys.healthAccessRequested) private var healthAccessRequested = false

    var body: some View {
        Group {
            if healthAccessRequested {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .tint(Theme.trail)
        .preferredColorScheme(Customization.shared.appearance.colorScheme)
        .onChange(of: Customization.shared.palette) { MainTabView.applyTabBarLook() }
        .task {
            if healthAccessRequested { await health.refresh() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && healthAccessRequested {
                Task { await health.refresh() }
            }
        }
    }
}

struct MainTabView: View {
    init() {
        Self.applyTabBarLook()
    }

    /// Dark trail-map tab bar with a trail-blaze yellow selected tab, in the chosen color scheme.
    /// Also repaints a tab bar that's already on screen when the scheme changes.
    static func applyTabBarLook() {
        let look = UITabBarAppearance()
        look.configureWithOpaqueBackground()
        look.backgroundColor = UIColor(Theme.tabBar)
        look.shadowColor = .clear
        for item in [look.stackedLayoutAppearance, look.inlineLayoutAppearance, look.compactInlineLayoutAppearance] {
            item.normal.iconColor = UIColor(Theme.tabInactive)
            item.normal.titleTextAttributes = [.foregroundColor: UIColor(Theme.tabInactive)]
            item.selected.iconColor = UIColor(Theme.blaze)
            item.selected.titleTextAttributes = [.foregroundColor: UIColor(Theme.blaze)]
        }
        UITabBar.appearance().standardAppearance = look
        UITabBar.appearance().scrollEdgeAppearance = look

        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        for window in windows {
            for bar in tabBars(in: window) {
                bar.standardAppearance = look
                bar.scrollEdgeAppearance = look
            }
        }
    }

    private static func tabBars(in view: UIView) -> [UITabBar] {
        if let bar = view as? UITabBar { return [bar] }
        return view.subviews.flatMap { tabBars(in: $0) }
    }

    var body: some View {
        TabView {
            ProgressScreen()
                .tabItem { Label("Progress", systemImage: "figure.walk") }
            FriendsPlaceholderScreen()
                .tabItem { Label("Friends", systemImage: "person.2.fill") }
            SettingsScreen()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}

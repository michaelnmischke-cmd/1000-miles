import Foundation
import FirebaseCore

/// Turns on Firebase, which keeps groups and shared totals in sync between phones.
/// It needs the GoogleService-Info.plist settings file from the Firebase console
/// (see docs/social-setup.md). Without it the app still works, just without friends.
enum Backend {
    private(set) static var isConfigured = false

    static func configure() {
        guard !isConfigured,
              Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        FirebaseApp.configure()
        isConfigured = true
    }
}

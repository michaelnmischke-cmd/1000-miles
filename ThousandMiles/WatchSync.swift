import Foundation
import WatchConnectivity

/// Sends this year's miles and the goal to the Apple Watch app, if there is a paired Watch.
/// Called after every Health refresh, and again when the goal changes in Settings.
final class WatchSync: NSObject, WCSessionDelegate {
    static let shared = WatchSync()

    private let queue = DispatchQueue(label: "WatchSync")
    private var dailyMiles: [Date: Double] = [:]
    private var lastSent: WatchSnapshot?
    private var hasMiles = false

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        // Resend when the goal changes in Settings.
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            self?.queue.async { self?.sendIfNeeded() }
        }
    }

    /// Call this after the app reads new miles from Health.
    func send(dailyMiles: [Date: Double]) {
        queue.async {
            self.dailyMiles = dailyMiles
            self.hasMiles = true
            self.sendIfNeeded()
        }
    }

    private var goal: Double {
        let saved = UserDefaults.standard.integer(forKey: SettingsKeys.goalMiles)
        return Double(saved > 0 ? saved : 1000)
    }

    /// Runs on `queue`.
    private func sendIfNeeded() {
        guard hasMiles, WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }

        let snapshot = WatchSnapshot(dailyMiles: dailyMiles, goal: goal)
        // Skip if nothing changed except the time.
        if let lastSent, lastSent.miles == snapshot.miles, lastSent.goal == snapshot.goal, lastSent.year == snapshot.year {
            return
        }

        do {
            // The Watch gets the latest copy next time it wakes the app.
            try session.updateApplicationContext(snapshot.message)
            lastSent = snapshot
        } catch {
            return
        }
        // If a 1000 Miles complication is on the watch face, wake it right away.
        // iOS allows about 50 of these a day, so they're saved for real changes.
        if session.isComplicationEnabled, session.remainingComplicationUserInfoTransfers > 0 {
            session.transferCurrentComplicationUserInfo(snapshot.message)
        }
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        queue.async { self.sendIfNeeded() }
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        // For example, the Watch app was just installed.
        queue.async {
            self.lastSent = nil
            self.sendIfNeeded()
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // The person switched to a different Apple Watch.
        queue.async { self.lastSent = nil }
        session.activate()
    }
}

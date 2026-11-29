import SwiftUI
import HealthKit
import WatchConnectivity
import WidgetKit
import Observation

@main
struct ThousandMilesWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchProgressView()
                .environment(model)
        }
    }
}

/// Receives miles from the iPhone, saves them for the complications,
/// and keeps the numbers on screen up to date.
@MainActor
@Observable
final class WatchModel {
    private(set) var result: WatchMiles.Result?
    private let receiver = PhoneReceiver()

    init() {
        receiver.onSnapshot = { [weak self] snapshot in
            snapshot.save()
            WidgetCenter.shared.reloadAllTimelines()
            Task { @MainActor in await self?.refresh() }
        }
        receiver.start()
    }

    func refresh() async {
        result = await WatchMiles.load()
    }

    /// Asks once for Health access on the Watch, so today's miles update even
    /// when the iPhone app hasn't been opened.
    func requestHealthAccess() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try? await HKHealthStore().requestAuthorization(toShare: [], read: MileageReader.readTypes)
    }
}

/// Listens for the miles the iPhone app sends (see ThousandMiles/WatchSync.swift).
final class PhoneReceiver: NSObject, WCSessionDelegate {
    var onSnapshot: ((WatchSnapshot) -> Void)?

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func handle(_ message: [String: Any]) {
        guard let snapshot = WatchSnapshot(message: message) else { return }
        DispatchQueue.main.async { self.onSnapshot?(snapshot) }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        // Pick up whatever the iPhone sent while this app was closed.
        if !session.receivedApplicationContext.isEmpty {
            handle(session.receivedApplicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    /// Sent when a 1000 Miles complication is on the watch face.
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        handle(userInfo)
    }
}

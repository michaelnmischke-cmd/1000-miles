import Foundation

/// The numbers the iPhone sends to the Apple Watch: this year's miles per day and the goal.
///
/// The Watch only keeps about a week of Health data, so it can't add up a whole
/// year by itself. The iPhone sends the full year whenever the app refreshes, and the
/// Watch app saves it where its complications can read it (the shared App Group).
///
/// Pure Foundation, so it builds for both the iPhone and the Watch.
struct WatchSnapshot: Codable, Equatable {
    /// Shared storage for the Watch app and its complications.
    static let appGroup = "group.app.thousandmiles"
    private static let storageKey = "watchSnapshot"
    private static let messageKey = "snapshot"

    var goal: Double
    var year: Int
    /// Miles per day, keyed by the start of each day in seconds since 1970.
    var miles: [String: Double]
    var sentAt: Date

    init(dailyMiles: [Date: Double], goal: Double, now: Date = Date(), calendar: Calendar = .current) {
        self.goal = goal
        self.year = calendar.component(.year, from: now)
        self.miles = Dictionary(uniqueKeysWithValues: dailyMiles.map { (String(Int($0.key.timeIntervalSince1970)), $0.value) })
        self.sentAt = now
    }

    /// This year's miles per day. Empty after January 1 until the iPhone sends the new year.
    func dailyMiles(now: Date = Date(), calendar: Calendar = .current) -> [Date: Double] {
        guard year == calendar.component(.year, from: now) else { return [:] }
        var result: [Date: Double] = [:]
        for (key, value) in miles {
            guard let seconds = Double(key) else { continue }
            result[Date(timeIntervalSince1970: seconds)] = value
        }
        return result
    }

    // MARK: Sending between iPhone and Watch

    var message: [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [Self.messageKey: data]
    }

    init?(message: [String: Any]) {
        guard let data = message[Self.messageKey] as? Data,
              let decoded = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else { return nil }
        self = decoded
    }

    // MARK: Saving on the Watch

    private static var storage: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.storage.set(data, forKey: Self.storageKey)
    }

    static func load() -> WatchSnapshot? {
        guard let data = storage.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(WatchSnapshot.self, from: data)
    }
}

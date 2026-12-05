import Foundation

/// Miles you typed in yourself, for a hike or walk your phone or watch didn't catch.
/// Used by both the app and the widgets.
struct LoggedMiles: Codable, Identifiable, Equatable {
    enum Activity: String, Codable, CaseIterable, Identifiable {
        case hike, walk, run, trailRun, treadmill, other

        var id: String { rawValue }

        var name: String {
            switch self {
            case .hike: "Hike"
            case .walk: "Walk"
            case .run: "Run"
            case .trailRun: "Trail run"
            case .treadmill: "Treadmill"
            case .other: "Other"
            }
        }

        var symbol: String {
            switch self {
            case .hike: "figure.hiking"
            case .walk: "figure.walk"
            case .run: "figure.run"
            case .trailRun: "mountain.2.fill"
            case .treadmill: "figure.run.treadmill"
            case .other: "shoeprints.fill"
            }
        }
    }

    var id = UUID()
    /// The day it happened. Only the day matters unless `startTime` is set.
    var date: Date
    var miles: Double
    var activity: Activity = .hike
    var note: String = ""

    /// Set when the phone or watch tracked part of the outing. Apple Health miles
    /// recorded between `startTime` and `startTime + duration` are then taken off,
    /// so the same steps aren't counted twice.
    var startTime: Date?
    var duration: TimeInterval?
    /// Miles Apple Health already recorded during that time, last time we checked.
    var alreadyInHealth: Double = 0

    var endTime: Date? {
        guard let startTime, let duration else { return nil }
        return startTime.addingTimeInterval(duration)
    }

    /// What this entry adds to your total.
    var countedMiles: Double {
        endTime == nil ? miles : max(miles - alreadyInHealth, 0)
    }

    var title: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? activity.name : note
    }

    /// Adds logged miles to the miles per day from Health (and other trackers).
    /// Only entries in the same calendar year as `now` count.
    static func adding(_ entries: [LoggedMiles], to tracked: [Date: Double], now: Date = Date(), calendar: Calendar = .current) -> [Date: Double] {
        guard !entries.isEmpty else { return tracked }
        let year = calendar.component(.year, from: now)
        var result = tracked
        for entry in entries where calendar.component(.year, from: entry.date) == year {
            let counted = entry.countedMiles
            guard counted > 0 else { continue }
            result[calendar.startOfDay(for: entry.date), default: 0] += counted
        }
        return result
    }
}

/// Where logged miles are saved. The app keeps them in its own storage and also copies
/// them to the App Group, which is how the widgets see them once the App Group is
/// turned on (it needs the paid Apple developer account). Keeping the app's own copy
/// means nothing is lost on the day the App Group switches on.
enum LoggedMilesStorage {
    static let appGroupID = "group.app.thousandmiles"
    private static let key = "loggedMiles"

    private static var shared: UserDefaults? { UserDefaults(suiteName: appGroupID) }

    static func load() -> [LoggedMiles] {
        // In the app, its own copy wins. The widget has no copy of its own, so it reads the App Group.
        guard let data = UserDefaults.standard.data(forKey: key) ?? shared?.data(forKey: key),
              let entries = try? JSONDecoder().decode([LoggedMiles].self, from: data) else { return [] }
        return entries
    }

    static func save(_ entries: [LoggedMiles]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: key)
        shared?.set(data, forKey: key)
    }
}

import Foundation
import HealthKit
import Observation
import WidgetKit

/// Keeps the miles you logged by hand on this iPhone.
/// `HealthStore.dailyMiles` adds them in, so totals, pace, badges, history,
/// the widgets and your groups all count them without knowing where they came from.
@MainActor
@Observable
final class LoggedMilesStore {
    static let shared = LoggedMilesStore()

    /// Newest first.
    private(set) var entries: [LoggedMiles] = []

    private let health = HKHealthStore()

    private init() {
        entries = LoggedMilesStorage.load().sorted { $0.date > $1.date }
    }

    /// Entries from the current calendar year, newest first.
    var thisYear: [LoggedMiles] {
        let year = Calendar.current.component(.year, from: Date())
        return entries.filter { Calendar.current.component(.year, from: $0.date) == year }
    }

    var thisYearTotal: Double { thisYear.map(\.countedMiles).reduce(0, +) }

    func entry(id: LoggedMiles.ID) -> LoggedMiles? {
        entries.first { $0.id == id }
    }

    /// Adds a new entry or replaces the one with the same id.
    func save(_ entry: LoggedMiles) async {
        var entry = entry
        entry.alreadyInHealth = await milesInHealth(during: entry)
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else {
            entries.append(entry)
        }
        persist()
    }

    func delete(id: LoggedMiles.ID) {
        entries.removeAll { $0.id == id }
        persist()
    }

    /// Health can get miles late (a watch that syncs hours afterward), so check again
    /// how much of each timed entry Health already has. Cheap when nothing is timed.
    func recheckHealth() async {
        var changed = false
        for index in entries.indices where entries[index].endTime != nil {
            let miles = await milesInHealth(during: entries[index])
            if abs(miles - entries[index].alreadyInHealth) > 0.005 {
                entries[index].alreadyInHealth = miles
                changed = true
            }
        }
        if changed { persist() }
    }

    private func persist() {
        entries.sort { $0.date > $1.date }
        LoggedMilesStorage.save(entries)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Miles Apple Health recorded during the entry's time window: walking + running
    /// distance, or steps turned into miles if that's more (for step-only trackers like WHOOP).
    private func milesInHealth(during entry: LoggedMiles) async -> Double {
        guard let start = entry.startTime, let end = entry.endTime,
              HKHealthStore.isHealthDataAvailable() else { return 0 }
        let distance = await sum(of: MileageReader.distanceType, unit: .mile(), from: start, to: end)
        let steps = await sum(of: MileageReader.stepType, unit: .count(), from: start, to: end)
        return max(distance, steps * MileageReader.defaultMilesPerStep)
    }

    private func sum(of type: HKQuantityType, unit: HKUnit, from start: Date, to end: Date) async -> Double {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: predicate),
            options: .cumulativeSum
        )
        let result = try? await query.result(for: health)
        return result?.sumQuantity()?.doubleValue(for: unit) ?? 0
    }
}

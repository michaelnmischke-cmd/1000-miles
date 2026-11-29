import Foundation
import HealthKit
import SwiftUI

/// Works out the year's progress on the Watch. Used by the Watch app and its complications.
///
/// The full year comes from the iPhone (see WatchSnapshot). The Watch's own Health data
/// is mixed in for the last few days, so today's miles keep moving even when the
/// iPhone app hasn't been opened. For each day the bigger number wins, so a walk
/// that both devices saw is only counted once.
enum WatchMiles {
    struct Result {
        let progress: YearProgress
        /// False when there's nothing from the iPhone or the Watch yet.
        let hasData: Bool
        /// False until the iPhone has sent its numbers at least once.
        let hasPhoneData: Bool
    }

    static func load(now: Date = Date()) async -> Result {
        let snapshot = WatchSnapshot.load()
        var daily = snapshot?.dailyMiles(now: now) ?? [:]
        let fromWatch = await readWatchHealth(now: now)
        for (day, miles) in fromWatch {
            daily[day] = max(daily[day] ?? 0, miles)
        }

        var hasData = snapshot != nil || !fromWatch.isEmpty
        #if targetEnvironment(simulator)
        // The Simulator has no real steps, so show made-up miles until the iPhone sends some.
        if snapshot == nil && daily.isEmpty {
            daily = MileageReader.sampleData(now: now)
            hasData = true
        }
        #endif

        let goal = snapshot?.goal ?? 1000
        return Result(
            progress: YearProgress(dailyMiles: daily, goal: goal, now: now),
            hasData: hasData,
            hasPhoneData: snapshot != nil
        )
    }

    static func sample() -> Result {
        Result(progress: YearProgress(dailyMiles: MileageReader.sampleData(), goal: 1000), hasData: true, hasPhoneData: true)
    }

    /// The Watch keeps only recent Health data, which is all we need it for.
    /// Returns nothing if Health access wasn't given or the Watch is locked.
    private static func readWatchHealth(now: Date) async -> [Date: Double] {
        guard HKHealthStore.isHealthDataAvailable() else { return [:] }
        return (try? await MileageReader(store: HKHealthStore()).dailyMiles(now: now)) ?? [:]
    }
}

/// Trailhead colors for the Watch. The Watch is always dark, so these are the dark-mode
/// values from Shared/Theme.swift.
enum WatchTheme {
    static let trail = Color(red: 1.0, green: 0.42, blue: 0.29)       // #FF6B4A
    static let forest = Color(red: 0.50, green: 0.78, blue: 0.61)     // #7FC79B
    static let blaze = Color(red: 0.95, green: 0.76, blue: 0.31)      // #F2C14E
    static let signText = Color(red: 0.95, green: 0.90, blue: 0.78)   // #F1E6C8
    static let muted = Color(red: 0.56, green: 0.65, blue: 0.59)      // #8FA596
    static let track = Color(red: 0.14, green: 0.22, blue: 0.18)      // #24372D

    static func display(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight).width(.compressed)
    }
}

extension Double {
    /// "12.3"
    var watchMilesText: String { formatted(.number.precision(.fractionLength(1))) }
    /// "1,000"
    var watchWholeText: String { formatted(.number.precision(.fractionLength(0))) }
}

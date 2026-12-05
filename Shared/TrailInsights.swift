import Foundation

/// Pace, streaks and history worked out from daily miles and the goal.
/// Pure math with no UI, so the app and the widget's reminder updates share it.
struct TrailInsights {
    struct Day: Identifiable {
        let date: Date
        let miles: Double
        /// Miles walked from January 1 through the end of this day.
        let cumulative: Double
        var id: Date { date }
    }

    struct Period: Identifiable {
        let start: Date
        let miles: Double
        var id: Date { start }
    }

    let goal: Double
    let year: Int
    let now: Date
    let calendar: Calendar
    /// Every day from January 1 through today, oldest first, including zero-mile days.
    let days: [Day]
    let total: Double
    let today: Double
    let daysInYear: Int
    /// Whole days already over this year (today doesn't count yet).
    let daysElapsed: Int

    init(dailyMiles: [Date: Double], goal: Double, now: Date = Date(), calendar: Calendar = .current) {
        self.goal = max(goal, 1)
        self.now = now
        self.calendar = calendar
        let year = calendar.component(.year, from: now)
        self.year = year

        let startOfToday = calendar.startOfDay(for: now)
        let yearInterval = calendar.dateInterval(of: .year, for: now)
        let startOfYear = yearInterval?.start ?? startOfToday
        let endOfYear = yearInterval?.end ?? now
        daysInYear = max(calendar.dateComponents([.day], from: startOfYear, to: endOfYear).day ?? 365, 1)
        daysElapsed = max(calendar.dateComponents([.day], from: startOfYear, to: startOfToday).day ?? 0, 0)

        var byDay: [Date: Double] = [:]
        for (date, miles) in dailyMiles where calendar.component(.year, from: date) == year {
            byDay[calendar.startOfDay(for: date), default: 0] += miles
        }

        var list: [Day] = []
        var running = 0.0
        var day = startOfYear
        while day <= startOfToday {
            let miles = byDay[day] ?? 0
            running += miles
            list.append(Day(date: day, miles: miles, cumulative: running))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        days = list
        total = running
        today = byDay[startOfToday] ?? 0
    }

    // MARK: - Pace

    /// The steady daily amount that reaches the goal on December 31 (2.74 mi for 1000).
    var dailyTarget: Double { goal / Double(daysInYear) }
    /// Where you'd be at the start of today walking exactly the daily target.
    var expectedByNow: Double { goal * Double(daysElapsed) / Double(daysInYear) }
    /// Positive means ahead of pace, negative means behind.
    var aheadBy: Double { total - expectedByNow }
    var isAhead: Bool { aheadBy >= 0 }
    /// How many days of walking the lead (or gap) is worth.
    var daysAhead: Double { aheadBy / dailyTarget }
    var milesLeft: Double { max(goal - total, 0) }
    var isComplete: Bool { total >= goal }
    /// Days still to walk, counting today.
    var daysLeft: Int { max(daysInYear - daysElapsed, 1) }
    /// Miles a day from today on that finish exactly on December 31.
    var paceToFinish: Double { milesLeft / Double(daysLeft) }
    /// Miles a day that close today's gap within `days` days (just the daily target when ahead).
    func catchUpPace(overDays days: Int) -> Double {
        dailyTarget + max(-aheadBy, 0) / Double(max(days, 1))
    }
    /// What's left of today's daily target.
    var leftToday: Double { max(dailyTarget - today, 0) }
    var hitTargetToday: Bool { hitTarget(today) }

    /// Average miles per finished day so far this year.
    var averagePerDay: Double {
        daysElapsed > 0 ? (total - today) / Double(daysElapsed) : today
    }

    /// Where you'd end the year if you keep your average.
    var projectedTotal: Double {
        let avg = averagePerDay
        return total - today + max(today, avg) + avg * Double(daysLeft - 1)
    }

    /// The day you'd reach the goal at your average, or nil if that's after this year.
    var projectedFinish: Date? {
        if isComplete { return days.first { $0.cumulative >= goal }?.date }
        let avg = averagePerDay
        guard avg > 0.01 else { return nil }
        let needed = Int((milesLeft / avg).rounded(.up))
        guard let date = calendar.date(byAdding: .day, value: needed, to: calendar.startOfDay(for: now)),
              calendar.component(.year, from: date) == year else { return nil }
        return date
    }

    // MARK: - Streaks

    /// A day counts toward a streak when you walked at least the daily target.
    func hitTarget(_ miles: Double) -> Bool { miles + 0.005 >= dailyTarget }

    /// Days in a row you hit the target. Today only counts once you've hit it,
    /// so a streak isn't broken just because the day isn't over yet.
    var currentStreak: Int {
        var count = 0
        var index = days.count - 1
        if index >= 0, !hitTarget(days[index].miles) { index -= 1 }
        while index >= 0, hitTarget(days[index].miles) {
            count += 1
            index -= 1
        }
        return count
    }

    var bestStreak: Int {
        var best = 0
        var run = 0
        for day in days {
            run = hitTarget(day.miles) ? run + 1 : 0
            best = max(best, run)
        }
        return best
    }

    /// The first day a streak reached `length` days, or nil if none has yet.
    func dayStreakReached(_ length: Int) -> Date? {
        var run = 0
        for day in days {
            run = hitTarget(day.miles) ? run + 1 : 0
            if run >= length { return day.date }
        }
        return nil
    }

    // MARK: - History

    /// The first day your yearly total reached `miles`.
    func dateReached(_ miles: Double) -> Date? {
        guard miles > 0 else { return days.first?.date }
        return days.first { $0.cumulative + 0.0001 >= miles }?.date
    }

    /// The first day you walked at least `miles` in one day.
    func firstDay(atLeast miles: Double) -> Date? {
        days.first { $0.miles + 0.0001 >= miles }?.date
    }

    /// Miles per week or per month (pass .weekOfYear or .month).
    func totals(by component: Calendar.Component) -> [Period] {
        var sums: [Date: Double] = [:]
        for day in days {
            let start = calendar.dateInterval(of: component, for: day.date)?.start ?? day.date
            sums[start, default: 0] += day.miles
        }
        return sums
            .map { Period(start: $0.key, miles: $0.value) }
            .sorted { $0.start < $1.start }
    }

    var bestDay: Day? { days.max { $0.miles < $1.miles }.flatMap { $0.miles > 0 ? $0 : nil } }
    func bestDays(_ count: Int) -> [Day] {
        Array(days.filter { $0.miles > 0 }.sorted { $0.miles > $1.miles }.prefix(count))
    }
    /// Days with at least a tenth of a mile.
    var activeDays: Int { days.filter { $0.miles >= 0.1 }.count }
    /// Miles in the last 7 days, including today.
    var lastSevenDays: Double { days.suffix(7).reduce(0) { $0 + $1.miles } }
}

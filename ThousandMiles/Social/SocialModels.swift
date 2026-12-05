import Foundation

/// Your name and emoji as group members see them.
struct Profile: Codable, Equatable {
    var displayName: String
    var emoji: String
}

/// A group of friends or family who share a trail.
/// Stored at groups/{id} in Firestore.
struct TrailGroup: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var ownerId: String
    var memberIds: [String]
    /// The 6-letter code others type to join.
    var inviteCode: String
}

/// One of your side trails as group members see it: just the totals.
struct SharedSideTrail: Codable, Equatable, Hashable {
    var name: String
    var unit: String
    var target: Int
    var yearTotal: Int
    var weekTotal: Int
    var monthTotal: Int

    /// Goals match across people by name, ignoring case and spaces ("Pull-ups" = "pull ups").
    var matchKey: String { SharedSideTrail.key(for: name) }

    static func key(for name: String) -> String {
        name.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

/// A member's latest numbers, copied into each group they're in.
/// Stored at groups/{groupId}/members/{uid}. Only totals leave the phone.
struct MemberStats: Codable, Identifiable, Equatable {
    var uid: String
    var displayName: String
    var emoji: String
    var year: Int
    var goalMiles: Double
    var yearMiles: Double
    var weekKey: String
    var weekMiles: Double
    var monthKey: String
    var monthMiles: Double
    var sideTrails: [SharedSideTrail]
    /// Your total so far in each group challenge, by challenge id.
    var challengeTotals: [String: Double]? = nil
    var updatedAt: Date

    var id: String { uid }
}

/// A high five someone sent you. Stored at groups/{groupId}/highFives/{id}
/// and deleted once you've seen it.
struct HighFive: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var from: String
    var fromName: String
    var fromEmoji: String
    var to: String
    var createdAt: Date
}

/// A high five waiting on screen, with the group it came from.
struct PendingHighFive: Equatable {
    var groupId: String
    var highFive: HighFive
}

/// Week / month / year, for leaderboards.
enum Period: String, CaseIterable, Identifiable {
    case week, month, year
    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// "2026-W48", "2026-11", so last week's numbers don't count as this week's.
    static func weekKey(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", c.yearForWeekOfYear ?? 0, c.weekOfYear ?? 0)
    }

    static func monthKey(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }
}

/// What a group trail is showing: miles, or one side trail such as pull-ups.
enum TrailKind: Hashable, Identifiable {
    case miles
    case sideTrail(key: String, name: String)

    var id: String {
        switch self {
        case .miles: "miles"
        case .sideTrail(let key, _): "side-\(key)"
        }
    }

    var title: String {
        switch self {
        case .miles: "Miles"
        case .sideTrail(_, let name): name
        }
    }
}

/// One person on a group trail or leaderboard, for whatever the trail is showing.
struct TrailStanding: Identifiable, Equatable {
    var uid: String
    var displayName: String
    var emoji: String
    var isMe: Bool
    /// Amount for the chosen period (miles, or pull-ups etc.).
    var amount: Double
    /// Share of this person's own yearly goal, 0 to 1, for placing them on the trail.
    var yearFraction: Double
    var unit: String

    var id: String { uid }

    var amountText: String {
        unit == "mi" ? amount.milesText : amount.wholeText
    }
}

extension MemberStats {
    /// This member's numbers for a trail and period, or nil if they don't have that goal.
    func standing(for kind: TrailKind, period: Period, myUID: String?, now: Date = Date()) -> TrailStanding? {
        let thisYear = Calendar.current.component(.year, from: now)
        let current = year == thisYear
        let weekOK = current && weekKey == Period.weekKey(now)
        let monthOK = current && monthKey == Period.monthKey(now)

        switch kind {
        case .miles:
            let amount: Double = switch period {
            case .week: weekOK ? weekMiles : 0
            case .month: monthOK ? monthMiles : 0
            case .year: current ? yearMiles : 0
            }
            let yearAmount = current ? yearMiles : 0
            return TrailStanding(uid: uid, displayName: displayName, emoji: emoji, isMe: uid == myUID,
                                 amount: amount, yearFraction: min(yearAmount / max(goalMiles, 1), 1), unit: "mi")
        case .sideTrail(let key, _):
            guard let trail = sideTrails.first(where: { $0.matchKey == key }) else { return nil }
            let amount: Int = switch period {
            case .week: weekOK ? trail.weekTotal : 0
            case .month: monthOK ? trail.monthTotal : 0
            case .year: current ? trail.yearTotal : 0
            }
            let yearAmount = current ? trail.yearTotal : 0
            return TrailStanding(uid: uid, displayName: displayName, emoji: emoji, isMe: uid == myUID,
                                 amount: Double(amount),
                                 yearFraction: min(Double(yearAmount) / Double(max(trail.target, 1)), 1),
                                 unit: trail.unit)
        }
    }
}

// MARK: - Challenges

/// A mini-race inside a group, like "Weekend miles" or "Pull-ups in December".
/// Stored at groups/{groupId}/challenges/{id}.
struct Challenge: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    /// "miles", or the match key of a side trail like "pullups".
    var trailKey: String
    /// What's being counted, like "mi" or "pull-ups".
    var unit: String
    var start: Date
    /// The moment it ends (exclusive), e.g. midnight at the start of Monday.
    var end: Date
    var createdBy: String
    var createdByName: String
    var createdAt: Date

    var isMiles: Bool { trailKey == "miles" }

    func isActive(_ now: Date = Date()) -> Bool { now >= start && now < end }
    func hasEnded(_ now: Date = Date()) -> Bool { now >= end }
    func isUpcoming(_ now: Date = Date()) -> Bool { now < start }

    /// The days it covers, for the card: "Sat Nov 29 – Sun Nov 30".
    var dateText: String {
        let last = end.addingTimeInterval(-1)
        let style = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        if Calendar.current.isDate(start, inSameDayAs: last) { return start.formatted(style) }
        return "\(start.formatted(style)) – \(last.formatted(style))"
    }

    /// "2 days left", "Starts tomorrow", "Finished".
    func statusText(_ now: Date = Date()) -> String {
        let calendar = Calendar.current
        if hasEnded(now) { return "Finished" }
        if isUpcoming(now) {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: start)).day ?? 0
            return days <= 1 ? "Starts tomorrow" : "Starts in \(days) days"
        }
        let hours = end.timeIntervalSince(now) / 3600
        if hours < 24 { return "\(max(Int(hours.rounded(.up)), 1)) hours left" }
        let days = Int((hours / 24).rounded(.up))
        return "\(days) days left"
    }

    /// The miles or side-trail amount you've done inside the challenge's dates.
    func total(dailyMiles: [Date: Double], goals: [CustomGoal]) -> Double {
        if isMiles {
            return dailyMiles.filter { $0.key >= start && $0.key < end }.values.reduce(0, +)
        }
        guard let goal = goals.first(where: { SharedSideTrail.key(for: $0.name) == trailKey }) else { return 0 }
        return Double(goal.entries.filter { $0.date >= start && $0.date < end }.reduce(0) { $0 + $1.amount })
    }
}

/// How long a new challenge runs.
enum ChallengeLength: String, CaseIterable, Identifiable {
    case weekend, week, month
    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekend: "This weekend"
        case .week: "Next 7 days"
        case .month: "This month"
        }
    }

    /// Start and end for a challenge made now.
    func dates(from now: Date = Date(), calendar: Calendar = .current) -> (start: Date, end: Date) {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .weekend:
            // Saturday 00:00 to Monday 00:00. If it's already the weekend, this one.
            let weekday = calendar.component(.weekday, from: today) // 1 = Sunday, 7 = Saturday
            let saturday: Date
            switch weekday {
            case 7: saturday = today
            case 1: saturday = calendar.date(byAdding: .day, value: -1, to: today)!
            default: saturday = calendar.date(byAdding: .day, value: 7 - weekday, to: today)!
            }
            return (saturday, calendar.date(byAdding: .day, value: 2, to: saturday)!)
        case .week:
            return (today, calendar.date(byAdding: .day, value: 7, to: today)!)
        case .month:
            let month = calendar.dateInterval(of: .month, for: today)!
            return (month.start, month.end)
        }
    }

    func defaultTitle(for kind: TrailKind) -> String {
        let what = kind == .miles ? "miles" : kind.title.lowercased()
        switch self {
        case .weekend: return "Weekend \(what)"
        case .week: return "7-day \(what)"
        case .month: return "\(Date().formatted(.dateTime.month(.wide))) \(what)"
        }
    }
}

// MARK: - Feed

/// A cheer in a group's feed, like "🔥 Nice weekend, everyone!", with emoji reactions.
/// Stored at groups/{groupId}/feed/{id}.
struct FeedItem: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var from: String
    var fromName: String
    var fromEmoji: String
    var text: String
    var createdAt: Date
    /// Who reacted with what: emoji to the uids that picked it.
    var reactions: [String: [String]] = [:]

    static let reactionChoices = ["👏", "🔥", "💪", "😂", "❤️"]

    static let quickCheers = [
        "Great job, everyone! 👏",
        "Who's walking tonight? 🚶",
        "Catch me if you can 😎",
        "Keep climbing! ⛰️",
        "Rest day today 😴",
    ]
}

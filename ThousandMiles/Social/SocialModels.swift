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

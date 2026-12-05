import Foundation
import UserNotifications

enum ReminderKeys {
    static let evening = "reminders.evening"
    /// Minutes after midnight, 19 * 60 = 7:00 PM.
    static let eveningMinutes = "reminders.eveningMinutes"
    static let weekly = "reminders.weekly"
    static let promptDismissed = "reminders.promptDismissed"
    static let defaultEveningMinutes = 19 * 60
}

/// Local notifications: an evening nudge on days you're short of your daily target,
/// and a Sunday evening summary. Nothing is sent from a server.
///
/// Notifications are planned a week ahead. A reminder's numbers are only filled in on the
/// day it goes out (when the app or the widget last checked Health); further ahead it
/// asks a question instead, so it never shows stale miles.
enum ReminderScheduler {
    static let eveningPrefix = "evening-"
    static let weeklyID = "weekly-summary"
    /// Sunday 6:00 PM.
    static let weeklyTime = DateComponents(hour: 18, minute: 0, weekday: 1)

    private static var calendar: Calendar { .current }

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func isAllowed() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Asks iOS for permission to show notifications. Returns true if allowed.
    static func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        return granted
    }

    /// The app calls this after each Health refresh and whenever reminder settings change.
    /// Reads the on/off switches and the goal from the app's settings.
    static func reschedule(dailyMiles: [Date: Double], now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter(isOurs))
        guard await isAllowed() else { return }

        let defaults = UserDefaults.standard
        let savedGoal = defaults.integer(forKey: SettingsKeys.goalMiles)
        let insights = TrailInsights(dailyMiles: dailyMiles, goal: savedGoal > 0 ? Double(savedGoal) : 1000, now: now)

        if defaults.bool(forKey: ReminderKeys.evening) {
            let minutes = defaults.object(forKey: ReminderKeys.eveningMinutes) as? Int ?? ReminderKeys.defaultEveningMinutes
            let startOfToday = calendar.startOfDay(for: now)
            for offset in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                      let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                      fire > now else { continue }
                // Already hit today's target: no nudge tonight.
                if offset == 0 && insights.hitTargetToday { continue }
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                    repeats: false
                )
                let request = UNNotificationRequest(
                    identifier: eveningPrefix + dayFormat.string(from: day),
                    content: eveningContent(insights, fireDate: fire),
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }

        if defaults.bool(forKey: ReminderKeys.weekly),
           let fire = calendar.nextDate(after: now, matching: weeklyTime, matchingPolicy: .nextTime) {
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                repeats: false
            )
            let request = UNNotificationRequest(identifier: weeklyID, content: weeklyContent(insights, fireDate: fire), trigger: trigger)
            try? await center.add(request)
        }
    }

    /// The widget calls this when it reads Health: it refreshes the numbers in reminders
    /// that are already planned, and drops tonight's nudge if today's target is met.
    /// It never adds new reminders, so it respects the switches in the app's Settings.
    static func refreshPending(dailyMiles: [Date: Double], now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        for request in await center.pendingNotificationRequests() where isOurs(request.identifier) {
            guard let trigger = request.trigger as? UNCalendarNotificationTrigger,
                  let fire = trigger.nextTriggerDate() else { continue }
            let goal = request.content.userInfo["goal"] as? Double ?? 1000
            let insights = TrailInsights(dailyMiles: dailyMiles, goal: goal, now: now)

            let content: UNNotificationContent
            if request.identifier.hasPrefix(eveningPrefix) {
                if calendar.isDate(fire, inSameDayAs: now) && insights.hitTargetToday {
                    center.removePendingNotificationRequests(withIdentifiers: [request.identifier])
                    continue
                }
                content = eveningContent(insights, fireDate: fire)
            } else {
                content = weeklyContent(insights, fireDate: fire)
            }
            try? await center.add(UNNotificationRequest(identifier: request.identifier, content: content, trigger: trigger))
        }
    }

    /// Shows tonight's nudge (or the weekly summary) in 5 seconds, so you can see what it looks like.
    static func sendTest(dailyMiles: [Date: Double], weekly: Bool = false) async {
        let defaults = UserDefaults.standard
        let savedGoal = defaults.integer(forKey: SettingsKeys.goalMiles)
        let insights = TrailInsights(dailyMiles: dailyMiles, goal: savedGoal > 0 ? Double(savedGoal) : 1000)
        let now = Date()
        let content = weekly ? weeklyContent(insights, fireDate: now) : eveningContent(insights, fireDate: now, forceNumbers: true)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "test-\(UUID().uuidString)", content: content, trigger: trigger)
        )
    }

    // MARK: - Text

    private static func isOurs(_ id: String) -> Bool {
        id.hasPrefix(eveningPrefix) || id == weeklyID
    }

    static func eveningContent(_ insights: TrailInsights, fireDate: Date, forceNumbers: Bool = false) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.sound = .default
        content.threadIdentifier = "evening"
        content.userInfo = ["goal": insights.goal]
        let target = insights.dailyTarget.milesText

        guard forceNumbers || calendar.isDate(fireDate, inSameDayAs: insights.now) else {
            content.title = "Evening check-in"
            content.body = "Got your \(target) mi in today? Open 1000 Miles to see where you stand."
            return content
        }

        if insights.hitTargetToday {
            content.title = "Today's target: done"
            content.body = "\(insights.today.milesText) mi today. Nice work."
            return content
        }

        content.title = "\(insights.leftToday.milesText) mi to go today"
        var body = "You're at \(insights.today.milesText) of today's \(target) mi."
        if insights.isAhead {
            body += " A short walk keeps you \(insights.aheadBy.milesText) mi ahead of pace."
        } else {
            body += " You're \(abs(insights.aheadBy).milesText) mi behind for the year, and an evening walk chips away at it."
        }
        if insights.currentStreak > 0 {
            body += " Your \(insights.currentStreak)-day streak is on the line."
        }
        content.body = body
        return content
    }

    static func weeklyContent(_ insights: TrailInsights, fireDate: Date) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.sound = .default
        content.threadIdentifier = "weekly"
        content.userInfo = ["goal": insights.goal]
        content.title = "Your week on the trail"

        // Only use numbers checked in the last 12 hours.
        guard fireDate.timeIntervalSince(insights.now) < 12 * 3600 else {
            content.body = "Your weekly summary is ready. Open 1000 Miles to see your week and your pace."
            return content
        }

        let week = insights.lastSevenDays
        let weekTarget = insights.dailyTarget * 7
        var body = "Last 7 days: \(week.milesText) mi (on pace is \(weekTarget.milesText))."
        body += " Year: \(insights.total.milesText) of \(insights.goal.wholeText) mi, "
        body += insights.isAhead
            ? "\(insights.aheadBy.milesText) mi ahead of pace."
            : "\(abs(insights.aheadBy).milesText) mi behind. \(insights.paceToFinish.milesText) mi a day gets you there."
        if insights.currentStreak >= 2 {
            body += " Streak: \(insights.currentStreak) days."
        }
        content.body = body
        return content
    }
}

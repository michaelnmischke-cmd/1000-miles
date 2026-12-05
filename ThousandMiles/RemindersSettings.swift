import SwiftUI
import UIKit
import UserNotifications

/// Settings > Reminders: evening nudge, weekly summary and a test button.
struct RemindersSection: View {
    @Environment(HealthStore.self) private var health
    @Environment(\.openURL) private var openURL
    @AppStorage(ReminderKeys.evening) private var evening = false
    @AppStorage(ReminderKeys.eveningMinutes) private var eveningMinutes = ReminderKeys.defaultEveningMinutes
    @AppStorage(ReminderKeys.weekly) private var weekly = false
    @State private var notificationsBlocked = false

    var body: some View {
        Section {
            Toggle("Evening nudge", isOn: $evening)
            if evening {
                DatePicker("Time", selection: eveningTime, displayedComponents: .hourAndMinute)
            }
            Toggle("Weekly summary", isOn: $weekly)

            if notificationsBlocked {
                Button("Allow notifications in iPhone Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            if evening || weekly {
                Button("Send a test reminder") {
                    Task { await ReminderScheduler.sendTest(dailyMiles: health.dailyMiles, weekly: !evening) }
                }
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("The evening nudge only comes on days you're short of your daily target, and tells you how far you have left. The weekly summary arrives Sunday at 6 PM.")
        }
        .onChange(of: evening) { _, isOn in Task { await apply(turnedOn: isOn) } }
        .onChange(of: weekly) { _, isOn in Task { await apply(turnedOn: isOn) } }
        .onChange(of: eveningMinutes) { _, _ in Task { await apply(turnedOn: false) } }
        .task { await checkBlocked() }
    }

    private var eveningTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: eveningMinutes / 60, minute: eveningMinutes % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                eveningMinutes = (parts.hour ?? 19) * 60 + (parts.minute ?? 0)
            }
        )
    }

    private func apply(turnedOn: Bool) async {
        let allowed = await ReminderScheduler.isAllowed()
        if turnedOn && !allowed {
            let granted = await ReminderScheduler.requestPermission()
            if !granted {
                notificationsBlocked = true
                evening = false
                weekly = false
                return
            }
        }
        await ReminderScheduler.reschedule(dailyMiles: health.dailyMiles)
        await checkBlocked()
    }

    private func checkBlocked() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsBlocked = status == .denied
    }
}

/// A one-time card on the Progress screen offering to turn reminders on.
struct ReminderPromptCard: View {
    @Environment(HealthStore.self) private var health
    @AppStorage(ReminderKeys.promptDismissed) private var dismissed = false
    @AppStorage(ReminderKeys.evening) private var evening = false
    @AppStorage(ReminderKeys.weekly) private var weekly = false

    var body: some View {
        if !dismissed && !evening && !weekly {
            VStack(alignment: .leading, spacing: 12) {
                Label("Want a nudge on evenings you're short of your daily miles, and a summary every Sunday?", systemImage: "bell.badge.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
                HStack(spacing: 12) {
                    Button {
                        Task {
                            if await ReminderScheduler.requestPermission() {
                                evening = true
                                weekly = true
                                await ReminderScheduler.reschedule(dailyMiles: health.dailyMiles)
                            }
                            dismissed = true
                        }
                    } label: {
                        Text("Turn on reminders")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .foregroundStyle(.white)
                            .background(Theme.trail, in: Capsule())
                    }
                    Button("Not now") { dismissed = true }
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.trail.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

/// Lets reminders show as banners even while the app is open (handy for the test button).
final class ReminderPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderPresenter()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

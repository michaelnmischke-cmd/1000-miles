import SwiftUI
import Charts

/// "Last 14 days" bars on a side trail's screen, like pull-ups per day. Tap a bar to see that day's count.
struct GoalDaysChart: View {
    let goal: CustomGoal
    let year: Int
    let color: Color

    @State private var selectedDay: Date?

    private struct DayCount: Identifiable {
        let date: Date
        let amount: Int
        var id: Date { date }
    }

    /// The last 14 days of this year, oldest first, including days with nothing logged.
    private var days: [DayCount] {
        let calendar = Calendar.current
        var byDay: [Date: Int] = [:]
        for entry in goal.entries(in: year, calendar: calendar) {
            byDay[calendar.startOfDay(for: entry.date), default: 0] += entry.amount
        }
        let today = calendar.startOfDay(for: Date())
        return (0..<14).reversed().compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: today),
                  calendar.component(.year, from: day) == year else { return nil }
            return DayCount(date: day, amount: byDay[day] ?? 0)
        }
    }

    var body: some View {
        let data = days
        let selected = data.first { $0.date == selectedDay }
        let sum = data.reduce(0) { $0 + $1.amount }

        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Last 14 days")

            if sum == 0 {
                Text("Your \(goal.unit) per day will show up here.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            } else {
                Chart {
                    ForEach(data) { day in
                        BarMark(
                            x: .value("Day", day.date, unit: .day),
                            y: .value(goal.unit, day.amount)
                        )
                        .foregroundStyle(color)
                        .opacity(selected == nil || selected?.id == day.id ? 1 : 0.35)
                        .cornerRadius(2)
                        .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                        .accessibilityValue("\(day.amount.formatted()) \(goal.unit)")
                    }
                    if let selected {
                        RuleMark(x: .value("Day", selected.date, unit: .day))
                            .foregroundStyle(.clear)
                            .annotation(position: .top, spacing: 0,
                                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ChartCallout(title: selected.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
                                             value: "\(selected.amount.formatted()) \(goal.unit)")
                            }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                            .foregroundStyle(Theme.inkMuted)
                    }
                }
                .chartYAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(Theme.track)
                        AxisValueLabel().foregroundStyle(Theme.inkMuted)
                    }
                }
                .chartTapSelection($selectedDay) { date in
                    barStart(for: date, in: data.map(\.date), unit: .day)
                }
                .frame(height: 140)
                .padding(.top, 28)

                Text("Tap a bar to see that day's \(goal.unit).")
                    .font(.caption2)
                    .foregroundStyle(Theme.inkMuted)
                    .opacity(selected == nil ? 1 : 0)
            }
        }
        .card()
    }
}

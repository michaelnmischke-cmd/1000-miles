import SwiftUI
import Charts

/// Charts of your miles by day, week and month, your climb against pace, and your best days.
struct HistoryScreen: View {
    let insights: TrailInsights

    enum Range: String, CaseIterable, Identifiable {
        case days = "30 days"
        case weeks = "Weeks"
        case months = "Months"
        var id: Self { self }
    }

    @State private var range: Range = .weeks
    /// The bar you tapped, by its start date.
    @State private var selectedStart: Date?

    private var periods: [TrailInsights.Period] {
        switch range {
        case .days: return insights.days.suffix(30).map { TrailInsights.Period(start: $0.date, miles: $0.miles) }
        case .weeks: return insights.totals(by: .weekOfYear)
        case .months: return insights.totals(by: .month)
        }
    }

    private var unit: Calendar.Component {
        switch range {
        case .days: return .day
        case .weeks: return .weekOfYear
        case .months: return .month
        }
    }

    private var target: Double {
        switch range {
        case .days: return insights.dailyTarget
        case .weeks: return insights.goal / 52
        case .months: return insights.goal / 12
        }
    }

    private var targetLabel: String {
        switch range {
        case .days: return "\(target.milesText) mi/day on pace"
        case .weeks: return "\(target.milesText) mi/week on pace"
        case .months: return "\(target.wholeText) mi/month on pace"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Range", selection: $range) {
                    ForEach(Range.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.top, 8)
                .onChange(of: range) { selectedStart = nil }

                barSection
                climbSection
                recordsSection
                bestDaysSection
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background {
            ZStack {
                Theme.paper
                TopoBackground()
            }
            .ignoresSafeArea()
        }
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    // MARK: - Sections

    private var barSection: some View {
        let data = periods
        let best = data.max { $0.miles < $1.miles }
        let sum = data.reduce(0) { $0 + $1.miles }
        let onPace = data.filter { $0.miles + 0.005 >= target }.count
        let selected = data.first { $0.start == selectedStart }
        return VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Miles by \(range == .days ? "day" : range == .weeks ? "week" : "month")")

            if sum == 0 {
                Text("Your miles will show up here.")
                    .foregroundStyle(Theme.inkMuted)
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                Chart {
                    ForEach(data) { period in
                        BarMark(
                            x: .value("Date", period.start, unit: unit),
                            y: .value("Miles", period.miles)
                        )
                        .foregroundStyle(period.id == best?.id ? Theme.forest : Theme.trail)
                        .opacity(selected == nil || selected?.id == period.id ? 1 : 0.35)
                        .cornerRadius(2)
                        .accessibilityLabel(label(for: period.start))
                        .accessibilityValue("\(period.miles.milesText) miles")
                    }
                    RuleMark(y: .value("On pace", target))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Theme.inkMuted)
                        .annotation(position: .top, alignment: .leading) {
                            if selected == nil {
                                Text(targetLabel)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.inkMuted)
                            }
                        }
                    if let selected {
                        RuleMark(x: .value("Date", selected.start, unit: unit))
                            .foregroundStyle(.clear)
                            .annotation(position: .top, spacing: 0,
                                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ChartCallout(title: calloutTitle(for: selected.start),
                                             value: "\(selected.miles.milesText) mi")
                            }
                    }
                }
                .chartXAxis { xAxis }
                .chartYAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(Theme.track)
                        AxisValueLabel().foregroundStyle(Theme.inkMuted)
                    }
                }
                .chartTapSelection($selectedStart) { date in
                    barStart(for: date, in: data.map(\.start), unit: unit, calendar: insights.calendar)
                }
                .frame(height: 190)
                .padding(.top, 28)

                Text("Tap a bar to see its miles.")
                    .font(.caption2)
                    .foregroundStyle(Theme.inkMuted)
                    .opacity(selected == nil ? 1 : 0)

                HStack {
                    stat(sum.milesText, "total")
                    stat((sum / Double(max(data.count, 1))).milesText, "average")
                    stat("\(onPace)/\(data.count)", "on pace")
                }
                if let best {
                    Label("Best \(range == .days ? "day" : range == .weeks ? "week" : "month"): \(best.miles.milesText) mi, \(label(for: best.start))",
                          systemImage: "star.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.forest)
                }
            }
        }
        .card()
    }

    private var xAxis: some AxisContent {
        let isDays = range == .days
        let format = isDays ? Date.FormatStyle().month(.abbreviated).day() : Date.FormatStyle().month(.narrow)
        return AxisMarks(values: .stride(by: isDays ? .day : .month, count: isDays ? 7 : 1)) { _ in
            AxisValueLabel(format: format)
                .foregroundStyle(Theme.inkMuted)
        }
    }

    /// Your running total against the steady line that ends at the goal on December 31.
    private var climbSection: some View {
        let start = insights.days.first?.date ?? Date()
        let end = insights.calendar.date(byAdding: .day, value: insights.daysInYear - 1, to: start) ?? start
        return VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Your climb")
            Chart {
                LineMark(x: .value("Date", start), y: .value("Miles", 0.0), series: .value("Line", "On pace"))
                    .foregroundStyle(Theme.inkMuted)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                LineMark(x: .value("Date", end), y: .value("Miles", insights.goal), series: .value("Line", "On pace"))
                    .foregroundStyle(Theme.inkMuted)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

                ForEach(insights.days) { day in
                    AreaMark(x: .value("Date", day.date), y: .value("Miles", day.cumulative))
                        .foregroundStyle(Theme.trail.opacity(0.12))
                    LineMark(x: .value("Date", day.date), y: .value("Miles", day.cumulative), series: .value("Line", "You"))
                        .foregroundStyle(Theme.trail)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
            }
            .chartXScale(domain: start...end)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.narrow))
                        .foregroundStyle(Theme.inkMuted)
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine().foregroundStyle(Theme.track)
                    AxisValueLabel().foregroundStyle(Theme.inkMuted)
                }
            }
            .frame(height: 180)

            HStack(spacing: 16) {
                legend(color: Theme.trail, dashed: false, text: "You")
                legend(color: Theme.inkMuted, dashed: true, text: "On pace for \(insights.goal.wholeText)")
            }
        }
        .card()
    }

    private var recordsSection: some View {
        let weeks = insights.totals(by: .weekOfYear)
        let months = insights.totals(by: .month)
        let bestWeek = weeks.max { $0.miles < $1.miles }
        let bestMonth = months.max { $0.miles < $1.miles }
        return VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Records this year")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                record("Best day", insights.bestDay.map { "\($0.miles.milesText) MI" } ?? "–",
                       insights.bestDay.map { label(for: $0.date, unit: .day) })
                record("Best week", bestWeek.map { "\($0.miles.milesText) MI" } ?? "–",
                       bestWeek.map { "Week of \(label(for: $0.start, unit: .day))" })
                record("Best month", bestMonth.map { "\($0.miles.milesText) MI" } ?? "–",
                       bestMonth.map { $0.start.formatted(.dateTime.month(.wide)) })
                record("Longest streak", "\(insights.bestStreak) DAYS",
                       "At \(insights.dailyTarget.milesText)+ mi a day")
                record("Active days", "\(insights.activeDays)",
                       "of \(insights.days.count) so far")
                record("Daily average", "\(insights.averagePerDay.milesText) MI",
                       "Pace needs \(insights.dailyTarget.milesText)")
            }
        }
        .card()
    }

    private var bestDaysSection: some View {
        let top = insights.bestDays(5)
        return VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Best days")
            if top.isEmpty {
                Text("Your biggest days will show up here.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            }
            ForEach(Array(top.enumerated()), id: \.element.id) { index, day in
                HStack {
                    Text("\(index + 1)")
                        .font(Theme.display(20, weight: .heavy))
                        .foregroundStyle(index == 0 ? Theme.trail : Theme.inkMuted)
                        .frame(width: 22, alignment: .leading)
                    Text(day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(day.miles.milesText) mi")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .card()
    }

    // MARK: - Helpers

    /// "Fri, Nov 14", "Week of Nov 10" or "November" for the bar you tapped.
    private func calloutTitle(for start: Date) -> String {
        switch range {
        case .days: return start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        case .weeks: return "Week of \(start.formatted(.dateTime.month(.abbreviated).day()))"
        case .months: return start.formatted(.dateTime.month(.wide))
        }
    }

    private func label(for date: Date, unit: Calendar.Component? = nil) -> String {
        switch unit ?? self.unit {
        case .month: return date.formatted(.dateTime.month(.wide))
        default: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(Theme.display(24, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(Theme.inkMuted)
        }
        .frame(maxWidth: .infinity)
    }

    private func record(_ title: String, _ value: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(1)
                .opacity(0.85)
            Text(value)
                .font(Theme.display(22, weight: .heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let detail {
                Text(detail)
                    .font(.system(size: 10))
                    .opacity(0.8)
                    .lineLimit(1)
            }
        }
        .signPlate()
    }

    private func legend(color: Color, dashed: Bool, text: String) -> some View {
        HStack(spacing: 6) {
            Capsule()
                .stroke(color, style: StrokeStyle(lineWidth: 2, dash: dashed ? [3, 3] : []))
                .frame(width: 18, height: 2)
            Text(text)
                .font(.caption2)
                .foregroundStyle(Theme.inkMuted)
        }
    }
}

/// A row on the Progress screen that opens the History screen.
struct HistoryLink: View {
    let insights: TrailInsights

    var body: some View {
        NavigationLink {
            HistoryScreen(insights: insights)
        } label: {
            HStack {
                Image(systemName: "chart.bar.xaxis")
                    .foregroundStyle(Theme.trail)
                Text("See your history")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("Weeks, months, best days")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.inkMuted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card()
    }
}

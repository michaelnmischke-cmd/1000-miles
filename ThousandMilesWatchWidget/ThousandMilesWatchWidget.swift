import WidgetKit
import SwiftUI

// Apple Watch complications and Smart Stack widget for 1000 Miles.
// The numbers come from WatchMiles (iPhone snapshot plus the Watch's own recent Health data).

struct WatchMilesEntry: TimelineEntry {
    let date: Date
    let result: WatchMiles.Result
}

struct WatchMilesProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchMilesEntry {
        WatchMilesEntry(date: Date(), result: WatchMiles.sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchMilesEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task { completion(WatchMilesEntry(date: Date(), result: await WatchMiles.load())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchMilesEntry>) -> Void) {
        Task {
            let entry = WatchMilesEntry(date: Date(), result: await WatchMiles.load())
            // Check again in about 15 minutes. watchOS may wait longer to save battery.
            // The Watch app also asks for a refresh whenever the iPhone sends new miles.
            let next = Date().addingTimeInterval(15 * 60)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

struct WatchMilesView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchMilesEntry

    private var p: YearProgress { entry.result.progress }
    private var hasData: Bool { entry.result.hasData }
    private var totalText: String { hasData ? p.total.watchWholeText : "–" }

    var body: some View {
        Group {
            switch family {
            case .accessoryCorner: corner
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            default: circular
            }
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    /// Ring that fills toward the goal, with this year's miles in the middle.
    private var circular: some View {
        Gauge(value: p.fraction) {
            Image(systemName: "figure.hiking")
        } currentValueLabel: {
            Text(totalText)
                .font(WatchTheme.display(18))
                .minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(WatchTheme.trail)
    }

    /// Hiker in the corner, with a curved bar from 0 to the goal.
    private var corner: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: "figure.hiking")
                .font(.system(size: 20, weight: .semibold))
                .widgetAccentable()
        }
        .widgetLabel {
            Gauge(value: p.fraction) {
                Text("mi")
            } currentValueLabel: {
                Text(totalText)
            } minimumValueLabel: {
                Text(totalText)
            } maximumValueLabel: {
                Text(p.goal.watchWholeText)
            }
            .tint(WatchTheme.trail)
        }
    }

    /// Also shows in the Smart Stack (turn the Digital Crown on the watch face).
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "figure.hiking")
                Text("1000 MILES")
                    .tracking(1)
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(WatchTheme.trail)
            .widgetAccentable()

            Text(hasData ? "\(p.total.watchMilesText) mi · \(p.percent)%" : "Open on iPhone")
                .font(WatchTheme.display(20, weight: .heavy))
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            Gauge(value: p.fraction) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(WatchTheme.trail)

            Text(subtitle)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var subtitle: String {
        if p.isComplete { return "Summit! Today \(p.today.watchMilesText) mi" }
        if p.aheadBy >= 0 { return "\(p.milesLeft.watchWholeText) to go · \(p.aheadBy.watchMilesText) ahead" }
        return "\(p.milesLeft.watchWholeText) to go · \(abs(p.aheadBy).watchMilesText) behind"
    }

    /// One line of text above the time, e.g. "847 of 1,000 mi".
    private var inline: some View {
        Label {
            Text(hasData ? "\(p.total.watchWholeText) of \(p.goal.watchWholeText) mi" : "1000 Miles")
        } icon: {
            Image(systemName: "figure.hiking")
        }
    }
}

struct ThousandMilesWatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ThousandMilesWatchWidget", provider: WatchMilesProvider()) { entry in
            WatchMilesView(entry: entry)
        }
        .configurationDisplayName("1000 Miles")
        .description("Your miles this year and how far to the summit.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct ThousandMilesWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        ThousandMilesWatchWidget()
    }
}

#Preview(as: .accessoryRectangular) {
    ThousandMilesWatchWidget()
} timeline: {
    WatchMilesEntry(date: Date(), result: WatchMiles.sample())
}

#Preview(as: .accessoryCircular) {
    ThousandMilesWatchWidget()
} timeline: {
    WatchMilesEntry(date: Date(), result: WatchMiles.sample())
}

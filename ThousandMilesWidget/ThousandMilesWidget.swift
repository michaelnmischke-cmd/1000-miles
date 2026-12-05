import WidgetKit
import SwiftUI
import HealthKit
import AppIntents

// MARK: - Settings people can change by long-pressing the widget > Edit Widget

struct GoalIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Yearly goal"
    static var description = IntentDescription("Set this to the same goal you use in the app.")

    @Parameter(title: "Goal (miles)", default: 1000)
    var goalMiles: Int

    @Parameter(title: "Style", default: .classic)
    var style: WidgetLook
}

/// How a home screen widget looks. Each widget can have its own (Edit Widget > Style).
enum WidgetLook: String, AppEnum {
    case classic, ring, minimal, mountain

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static var caseDisplayRepresentations: [WidgetLook: DisplayRepresentation] = [
        .classic: "Classic trail",
        .ring: "Progress ring",
        .minimal: "Big number",
        .mountain: "Mountain",
    ]
}

// MARK: - Data

struct MilesEntry: TimelineEntry {
    let date: Date
    let progress: YearProgress
    /// False when Health couldn't be read and there's nothing saved yet.
    let hasData: Bool
    var style: WidgetLook = .classic
}

struct MilesProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> MilesEntry {
        MilesEntry(date: Date(), progress: YearProgress(dailyMiles: MileageReader.sampleData(), goal: 1000), hasData: true)
    }

    func snapshot(for configuration: GoalIntent, in context: Context) async -> MilesEntry {
        if context.isPreview {
            return placeholder(in: context)
        }
        return await makeEntry(goal: configuration.goalMiles, style: configuration.style)
    }

    func timeline(for configuration: GoalIntent, in context: Context) async -> Timeline<MilesEntry> {
        let entry = await makeEntry(goal: configuration.goalMiles, style: configuration.style)
        // Check again in about 15 minutes. iOS may wait longer to save battery.
        let next = Date().addingTimeInterval(15 * 60)
        return Timeline(entries: [entry], policy: .after(next))
    }

    private func makeEntry(goal: Int, style: WidgetLook) async -> MilesEntry {
        // Pick up colors and trail choices from Settings > Customize (shared through the App Group).
        Customization.shared.reload()
        let daily = await loadMiles()
        // Keep tonight's reminder (if one is planned) in step with the latest miles.
        if let daily { await ReminderScheduler.refreshPending(dailyMiles: daily) }
        let progress = YearProgress(dailyMiles: daily ?? [:], goal: Double(max(goal, 1)))
        return MilesEntry(date: Date(), progress: progress, hasData: daily != nil, style: style)
    }

    /// Reads Health directly. While the phone is locked Health can't be read,
    /// so the last good result is saved and reused.
    private func loadMiles() async -> [Date: Double]? {
        // Miles logged by hand in the app. The widget only sees them once the App Group is on.
        let logged = LoggedMilesStorage.load()
        #if targetEnvironment(simulator)
        return LoggedMiles.adding(logged, to: MileageReader.sampleData())
        #else
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        if let fresh = try? await MileageReader(store: HKHealthStore()).dailyMiles(), !fresh.isEmpty {
            MilesCache.save(fresh)
            return LoggedMiles.adding(logged, to: fresh)
        }
        guard let cached = MilesCache.load() else { return logged.isEmpty ? nil : LoggedMiles.adding(logged, to: [:]) }
        return LoggedMiles.adding(logged, to: cached)
        #endif
    }
}

/// Saves the last miles the widget read, in the widget's own storage.
enum MilesCache {
    private static let key = "cachedDailyMiles"

    static func save(_ miles: [Date: Double]) {
        let plain = Dictionary(uniqueKeysWithValues: miles.map { (String($0.key.timeIntervalSince1970), $0.value) })
        UserDefaults.standard.set(plain, forKey: key)
    }

    static func load() -> [Date: Double]? {
        guard let plain = UserDefaults.standard.dictionary(forKey: key) as? [String: Double] else { return nil }
        let year = Calendar.current.component(.year, from: Date())
        var result: [Date: Double] = [:]
        for (key, value) in plain {
            guard let seconds = Double(key) else { continue }
            let day = Date(timeIntervalSince1970: seconds)
            // Ignore last year's miles after January 1.
            if Calendar.current.component(.year, from: day) == year {
                result[day] = value
            }
        }
        return result
    }
}

// MARK: - Views (Trailhead look, see docs/design-trailhead.md)

struct MilesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MilesEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            case .systemMedium:
                switch entry.style {
                case .classic: medium
                case .ring: ringMedium
                case .minimal: minimalMedium
                case .mountain: mountainMedium
                }
            default:
                switch entry.style {
                case .classic: small
                case .ring: ringSmall
                case .minimal: minimalSmall
                case .mountain: mountainSmall
                }
            }
        }
        .containerBackground(for: .widget) {
            switch family {
            case .systemSmall, .systemMedium:
                if entry.style == .mountain {
                    LinearGradient(colors: TrailBackdrop.skyColors(Customization.shared.sky.resolved()),
                                   startPoint: .top, endPoint: .bottom)
                } else if entry.style == .classic && family == .systemMedium {
                    Theme.signWood
                } else {
                    Theme.paper
                }
            default: Color.clear
            }
        }
    }

    private var p: YearProgress { entry.progress }

    /// Paper map: "MILE 847" with a little trail climbing in the corner.
    private var small: some View {
        ZStack(alignment: .topLeading) {
            TrailMap(fraction: p.fraction, lineWidth: 6, pinSize: 14, animated: false, sceneHeadroom: 10)
                .frame(width: 96, height: 72)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow("Mile")
                Text(entry.hasData ? p.total.wholeText : "–")
                    .font(Theme.display(40))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("of \(p.goal.wholeText)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.inkMuted)
            }
        }
    }

    /// Wooden trail sign with a straight trail and milestone ticks.
    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.hasData ? "MILE \(p.total.milesText)" : "OPEN 1000 MILES")
                    .font(Theme.display(32))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Eyebrow(p.isComplete ? "Summit!" : "\(p.milesLeft.wholeText) to go", color: Theme.signText)
            }
            StraightTrail(fraction: p.fraction, milestones: YearProgress.milestoneFractions)
                .frame(height: 22)
            HStack {
                Text("Jan 1")
                Spacer()
                Text(p.isComplete
                     ? "Today \(p.today.milesText) mi"
                     : (p.aheadBy >= 0
                        ? "\(p.aheadBy.milesText) mi ahead"
                        : "\(abs(p.aheadBy).milesText) mi behind"))
                    .foregroundStyle(p.aheadBy >= 0 || p.isComplete ? Theme.signText : Theme.blaze)
                Spacer()
                Text("Summit")
            }
            .font(.system(size: 10, weight: .semibold))
            .opacity(0.9)
        }
        .foregroundStyle(Theme.signText)
    }

    // MARK: Progress ring style

    private func ring(width: CGFloat) -> some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: width)
            Circle()
                .trim(from: 0, to: max(min(p.fraction, 1), 0.001))
                .stroke(Theme.trail, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(width / 2)
    }

    private var ringSmall: some View {
        ZStack {
            ring(width: 12)
            VStack(spacing: 0) {
                Text(entry.hasData ? p.total.wholeText : "–")
                    .font(Theme.display(34))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("of \(p.goal.wholeText) mi")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.inkMuted)
            }
            .padding(.horizontal, 20)
        }
    }

    private var ringMedium: some View {
        HStack(spacing: 16) {
            ZStack {
                ring(width: 12)
                Text("\(p.percent)%")
                    .font(Theme.display(28))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.horizontal, 18)
            }
            .frame(width: 118)
            detailColumn
        }
    }

    // MARK: Big number style

    private func bar(height: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(Theme.trail)
                    .frame(width: max(geo.size.width * min(p.fraction, 1), height))
            }
        }
        .frame(height: height)
    }

    private var minimalSmall: some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow("\(String(p.year)) trail")
            Spacer(minLength: 0)
            Text(entry.hasData ? p.total.wholeText : "–")
                .font(Theme.display(58))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.4)
                .lineLimit(1)
            Text("of \(p.goal.wholeText) miles")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.inkMuted)
            bar(height: 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var minimalMedium: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Eyebrow("\(String(p.year)) trail")
                Spacer()
                Eyebrow("\(p.percent)% of \(p.goal.wholeText)")
            }
            Text(entry.hasData ? "\(p.total.milesText) MI" : "OPEN 1000 MILES")
                .font(Theme.display(52))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            bar(height: 8)
            Text(paceText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(p.aheadBy >= 0 || p.isComplete ? Theme.forest : Theme.trail)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Mountain style

    /// The mountain picture from Settings > Customize, with the trail on it.
    private func mountainTrail(headroom: CGFloat) -> some View {
        TrailMap(fraction: p.fraction, lineWidth: 5, pinSize: 12, animated: false,
                 sceneHeadroom: headroom, sceneMargin: 22, sceneCornerRadius: 0, forcesMountain: true)
            .padding(.top, headroom)
    }

    private func tag(_ text: String, size: CGFloat) -> some View {
        Text(text)
            .font(Theme.display(size))
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Theme.paper.opacity(0.9), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var mountainSmall: some View {
        ZStack(alignment: .topLeading) {
            mountainTrail(headroom: 40)
            tag(entry.hasData ? "MILE \(p.total.wholeText)" : "–", size: 22)
        }
    }

    private var mountainMedium: some View {
        ZStack(alignment: .topLeading) {
            mountainTrail(headroom: 34)
            HStack {
                tag(entry.hasData ? "MILE \(p.total.milesText)" : "OPEN 1000 MILES", size: 24)
                Spacer()
                tag(p.isComplete ? "SUMMIT!" : "\(p.milesLeft.wholeText) TO GO", size: 16)
            }
        }
    }

    // MARK: Shared bits

    private var paceText: String {
        if p.isComplete { return "Summit reached · today \(p.today.milesText) mi" }
        return p.aheadBy >= 0
            ? "\(p.aheadBy.milesText) mi ahead of pace · \(p.milesLeft.wholeText) to go"
            : "\(abs(p.aheadBy).milesText) mi behind pace · \(p.milesLeft.wholeText) to go"
    }

    private var detailColumn: some View {
        VStack(alignment: .leading, spacing: 3) {
            Eyebrow("Mile")
            Text(entry.hasData ? p.total.milesText : "–")
                .font(Theme.display(36))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("of \(p.goal.wholeText) miles")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.inkMuted)
            Spacer(minLength: 2)
            Text(paceText)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(p.aheadBy >= 0 || p.isComplete ? Theme.forest : Theme.trail)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var circular: some View {
        Gauge(value: p.fraction) {
            Image(systemName: "figure.hiking")
        } currentValueLabel: {
            Text(entry.hasData ? p.total.wholeText : "–")
                .font(Theme.display(16))
                .minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("1000 MILES")
                .font(.system(size: 11, weight: .bold))
                .tracking(1)
                .widgetAccentable()
            Text("\(p.total.milesText) mi · \(p.percent)%")
                .font(Theme.display(20, weight: .heavy))
            Gauge(value: p.fraction) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
        }
    }

    /// One line above the clock on the lock screen, e.g. "847 of 1,000 mi".
    private var inline: some View {
        Label {
            Text(entry.hasData ? "\(p.total.wholeText) of \(p.goal.wholeText) mi" : "1000 Miles")
        } icon: {
            Image(systemName: "figure.hiking")
        }
    }
}

/// A flat trail for the medium widget: dotted ahead, blaze-yellow behind, a tick at each milestone.
struct StraightTrail: View {
    var fraction: Double
    var milestones: [Double]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, mid = geo.size.height / 2
            let f = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                line(from: 0, to: w, y: mid)
                    .stroke(Theme.signText.opacity(0.45), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [0.5, 7]))
                line(from: 0, to: w * f, y: mid)
                    .stroke(Theme.blaze, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                ForEach(milestones, id: \.self) { m in
                    Rectangle()
                        .fill(Theme.signText)
                        .frame(width: 1.5, height: geo.size.height * 0.8)
                        .position(x: w * m, y: mid)
                }
                Circle()
                    .fill(Theme.trail)
                    .overlay(Circle().strokeBorder(Theme.signText, lineWidth: 2))
                    .frame(width: 13, height: 13)
                    .position(x: w * f, y: mid)
            }
        }
    }

    private func line(from x0: CGFloat, to x1: CGFloat, y: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x0, y: y))
        p.addLine(to: CGPoint(x: x1, y: y))
        return p
    }
}

// MARK: - Widget

struct ThousandMilesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ThousandMilesWidget", intent: GoalIntent.self, provider: MilesProvider()) { entry in
            MilesWidgetView(entry: entry)
        }
        .configurationDisplayName("1000 Miles")
        .description("Your progress toward this year's goal.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct ThousandMilesWidgetBundle: WidgetBundle {
    var body: some Widget {
        ThousandMilesWidget()
    }
}

import SwiftUI

/// The Watch app's one screen: a ring toward the goal, then today, this week and pace.
struct WatchProgressView: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                if let result = model.result {
                    content(result)
                } else {
                    ProgressView()
                        .padding(.top, 40)
                }
            }
            .navigationTitle("1000 Miles")
        }
        .tint(WatchTheme.trail)
        .task {
            await model.requestHealthAccess()
            await model.refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
    }

    @ViewBuilder
    private func content(_ result: WatchMiles.Result) -> some View {
        let p = result.progress
        VStack(spacing: 12) {
            ring(p, hasData: result.hasData)

            if !result.hasPhoneData {
                Text("Open 1000 Miles on your iPhone to bring over your whole year.")
                    .font(.footnote)
                    .foregroundStyle(WatchTheme.muted)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 6) {
                row("Today", "\(p.today.watchMilesText) mi")
                row("This week", "\(p.thisWeek.watchMilesText) mi")
                if p.isComplete {
                    row("Summit", "Reached!", color: WatchTheme.blaze)
                } else {
                    row("To go", "\(p.milesLeft.watchWholeText) mi")
                    row(p.aheadBy >= 0 ? "Ahead" : "Behind",
                        "\(abs(p.aheadBy).watchMilesText) mi",
                        color: p.aheadBy >= 0 ? WatchTheme.forest : WatchTheme.trail)
                    row("Per day", "\(p.dailyPaceNeeded.watchMilesText) mi")
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func ring(_ p: YearProgress, hasData: Bool) -> some View {
        ZStack {
            Circle()
                .stroke(WatchTheme.track, lineWidth: 10)
            Circle()
                .trim(from: 0, to: max(p.fraction, 0.001))
                .stroke(WatchTheme.trail, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("MILE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(WatchTheme.muted)
                Text(hasData ? p.total.watchWholeText : "–")
                    .font(WatchTheme.display(40))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("of \(p.goal.watchWholeText)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(WatchTheme.muted)
            }
            .padding(.horizontal, 14)
        }
        .frame(width: 120, height: 120)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.total.watchWholeText) of \(p.goal.watchWholeText) miles, \(p.percent) percent")
    }

    private func row(_ label: String, _ value: String, color: Color = WatchTheme.signText) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(WatchTheme.muted)
            Spacer()
            Text(value)
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .font(.system(size: 15, weight: .semibold))
    }
}

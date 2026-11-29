import SwiftUI

/// Are you ahead of or behind the steady pace that finishes on December 31,
/// and what daily amount gets you back on track.
struct PaceSection: View {
    let insights: TrailInsights

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Pace")

            if insights.isComplete {
                Text("SUMMIT REACHED")
                    .font(Theme.display(30))
                    .foregroundStyle(Theme.forest)
                Text("You hit your \(insights.goal.wholeText) mile goal. Every mile from here is a bonus.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            } else {
                headline
                PaceBar(insights: insights)
                    .frame(height: 14)
                rows
            }
        }
        .card()
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(insights.isAhead
                     ? "\(insights.aheadBy.milesText) MI AHEAD"
                     : "\(abs(insights.aheadBy).milesText) MI BEHIND")
                    .font(Theme.display(30))
                    .monospacedDigit()
            } icon: {
                Image(systemName: insights.isAhead ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 18, weight: .heavy))
            }
            .foregroundStyle(insights.isAhead ? Theme.forest : Theme.trail)

            Text(summary)
                .font(.footnote)
                .foregroundStyle(Theme.inkMuted)
        }
    }

    private var summary: String {
        let days = Int(abs(insights.daysAhead).rounded())
        let target = insights.dailyTarget.formatted(.number.precision(.fractionLength(2)))
        if days == 0 {
            return "Right on the \(target) mi a day pace. \(insights.daysLeft) days left."
        }
        let dayWord = days == 1 ? "day" : "days"
        return insights.isAhead
            ? "About \(days) \(dayWord) ahead of the \(target) mi a day pace. \(insights.daysLeft) days left."
            : "About \(days) \(dayWord) behind the \(target) mi a day pace. \(insights.daysLeft) days left."
    }

    private var rows: some View {
        VStack(spacing: 8) {
            row(icon: "sun.max.fill",
                label: "Today",
                value: insights.hitTargetToday
                    ? "\(insights.today.milesText) mi · target hit"
                    : "\(insights.today.milesText) of \(insights.dailyTarget.milesText) mi")

            row(icon: "flag.checkered",
                label: "To finish on Dec 31",
                value: "\(insights.paceToFinish.milesText) mi a day")

            if !insights.isAhead {
                row(icon: "arrow.uturn.up",
                    label: "Back on pace in 2 weeks",
                    value: "\(insights.catchUpPace(overDays: 14).milesText) mi a day",
                    highlight: true)
            }

            row(icon: "chart.line.uptrend.xyaxis",
                label: "At your average",
                value: projection)
        }
    }

    private var projection: String {
        if let finish = insights.projectedFinish {
            return "Summit around \(finish.formatted(.dateTime.month(.abbreviated).day()))"
        }
        return "About \(insights.projectedTotal.wholeText) mi by Dec 31"
    }

    private func row(icon: String, label: String, value: String, highlight: Bool = false) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .frame(width: 18)
                .foregroundStyle(highlight ? Theme.trail : Theme.inkMuted)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(highlight ? Theme.trail : Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A bar from 0 to the goal: filled to where you are, with a tick where
/// steady pace would have you today.
struct PaceBar: View {
    let insights: TrailInsights

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let you = min(insights.total / insights.goal, 1)
            let pace = min(insights.expectedByNow / insights.goal, 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                    .frame(height: 8)
                Capsule().fill(insights.isAhead ? Theme.forest : Theme.trail)
                    .frame(width: max(width * you, 8), height: 8)
                Rectangle()
                    .fill(Theme.ink)
                    .frame(width: 2, height: 14)
                    .offset(x: min(max(width * pace - 1, 0), width - 2))
            }
            .frame(height: geo.size.height)
        }
        .accessibilityElement()
        .accessibilityLabel("Pace")
        .accessibilityValue("\(insights.total.milesText) miles walked, on-pace mark at \(insights.expectedByNow.milesText)")
    }
}

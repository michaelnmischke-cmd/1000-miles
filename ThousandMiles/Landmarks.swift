import SwiftUI

/// Named checkpoints along the mountain. Each sits at a share of your goal,
/// so they move with it (Base Camp is 100 mi on a 1000 mi goal, 50 on a 500).
struct Landmark: Identifiable {
    let name: String
    let fraction: Double
    let symbol: String
    let blurb: String
    var id: String { name }

    static let all: [Landmark] = [
        Landmark(name: "Trailhead", fraction: 0, symbol: "signpost.right.fill", blurb: "Where every year starts."),
        Landmark(name: "Pine Grove", fraction: 0.05, symbol: "tree.fill", blurb: "First shade on the trail."),
        Landmark(name: "Base Camp", fraction: 0.10, symbol: "tent.fill", blurb: "Tents up, boots laced."),
        Landmark(name: "Creek Crossing", fraction: 0.20, symbol: "drop.fill", blurb: "Rock-hop across the cold water."),
        Landmark(name: "Switchbacks", fraction: 0.30, symbol: "figure.hiking", blurb: "Zig, zag, climb."),
        Landmark(name: "Eagle Lookout", fraction: 0.40, symbol: "binoculars.fill", blurb: "The valley opens up below."),
        Landmark(name: "Halfway Hut", fraction: 0.50, symbol: "house.fill", blurb: "Halfway. Hot cocoa's on."),
        Landmark(name: "Alpine Lake", fraction: 0.60, symbol: "water.waves", blurb: "Still water and big views."),
        Landmark(name: "Tree Line", fraction: 0.70, symbol: "leaf.fill", blurb: "The forest falls away."),
        Landmark(name: "Ridge Camp", fraction: 0.80, symbol: "mountain.2.fill", blurb: "Wind, stars and one last camp."),
        Landmark(name: "False Summit", fraction: 0.90, symbol: "cloud.fog.fill", blurb: "Not quite the top. Keep going."),
        Landmark(name: "Summit", fraction: 1.0, symbol: "flag.checkered", blurb: "The top of your year."),
    ]
}

extension TrailInsights {
    func miles(at landmark: Landmark) -> Double { landmark.fraction * goal }
    func isReached(_ landmark: Landmark) -> Bool { total + 0.0001 >= miles(at: landmark) }
    var lastLandmark: Landmark { Landmark.all.last(where: isReached) ?? Landmark.all[0] }
    var nextLandmark: Landmark? { Landmark.all.first { !isReached($0) } }
}

/// The next checkpoint up the mountain, and every one you've unlocked.
struct LandmarksSection: View {
    let insights: TrailInsights
    @State private var showAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Trail landmarks")

            if let next = insights.nextLandmark {
                nextCard(next)
            } else {
                Label("You've reached every landmark, summit included.", systemImage: "flag.checkered")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.forest)
            }

            DisclosureGroup(isExpanded: $showAll) {
                VStack(spacing: 0) {
                    ForEach(Landmark.all) { landmark in
                        landmarkRow(landmark)
                    }
                }
                .padding(.top, 8)
            } label: {
                let reached = Landmark.all.filter(insights.isReached).count
                Text("All landmarks · \(reached) of \(Landmark.all.count) reached")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.inkMuted)
        }
        .card()
    }

    private func nextCard(_ next: Landmark) -> some View {
        let from = insights.miles(at: insights.lastLandmark)
        let to = insights.miles(at: next)
        let left = max(to - insights.total, 0)
        let share = to > from ? (insights.total - from) / (to - from) : 0
        let avg = max(insights.averagePerDay, insights.dailyTarget * 0.25)
        let days = Int((left / avg).rounded(.up))

        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: next.symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.signText)
                .frame(width: 46, height: 46)
                .background(Theme.signWood, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT: \(next.name.uppercased())")
                    .font(Theme.display(22, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("\(left.milesText) mi to go · about \(days) \(days == 1 ? "day" : "days") at your pace")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.inkMuted)
                ProgressView(value: min(max(share, 0), 1))
                    .tint(Theme.trail)
                Text("Last reached: \(insights.lastLandmark.name)")
                    .font(.caption2)
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func landmarkRow(_ landmark: Landmark) -> some View {
        let reached = insights.isReached(landmark)
        let miles = insights.miles(at: landmark)
        let date = reached ? insights.dateReached(miles) : nil
        return HStack(spacing: 12) {
            Image(systemName: reached ? landmark.symbol : "lock.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(reached ? Theme.forest : Theme.inkMuted)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(landmark.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(reached ? Theme.ink : Theme.inkMuted)
                Text(reached ? landmark.blurb : "Unlocks at mile \(miles.wholeText)")
                    .font(.caption)
                    .foregroundStyle(Theme.inkMuted)
            }
            Spacer()
            Text(date.map { $0.formatted(.dateTime.month(.abbreviated).day()) } ?? "\(miles.wholeText) mi")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(reached ? Theme.forest : Theme.inkMuted)
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
    }
}

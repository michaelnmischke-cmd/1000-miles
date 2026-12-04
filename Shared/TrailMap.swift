import SwiftUI

/// The year drawn as a trail: dotted where you still have to walk, solid where you've been,
/// wooden signs at each milestone, and a pin where you are now.
/// Used on the Progress screen, the onboarding screen and (without signs) the small widget.
struct TrailMap: View {
    /// How far along the year's goal you are, 0 to 1.
    var fraction: Double
    /// Milestones as (fraction of goal, label), e.g. (0.25, "250").
    var milestones: [(fraction: Double, label: String)] = []
    /// Text on the "you are here" tag, e.g. "You · 847.3". Nil hides the tag.
    var youLabel: String? = nil
    var lineWidth: CGFloat = 5
    var pinSize: CGFloat = 12
    /// Widgets are still images, so they skip the fill-up animation.
    var animated = true
    /// Draws the picture chosen in Settings > Customize (mountain, sky, trees) behind the trail.
    var showsScene = true
    /// How far the mountain picture reaches above the trail's top, leaving sky around the summit.
    var sceneHeadroom: CGFloat = 34
    /// How far the picture reaches past the trail's sides and bottom (default: 30% of the headroom).
    var sceneMargin: CGFloat? = nil
    var sceneCornerRadius: CGFloat = 14
    /// Shows the mountain even when Settings > Customize says "Trail map" (the Mountain widget style).
    var forcesMountain = false

    @State private var shown: Double = 0

    private var drawn: Double { animated ? shown : min(max(fraction, 0), 1) }

    var body: some View {
        let look = Customization.shared
        let onMountain = forcesMountain || (showsScene && look.backdrop == .mountain)
        let width = lineWidth * look.trailWidth.scale
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let here = TrailShape.point(at: drawn, in: rect)
            ZStack(alignment: .topLeading) {
                TrailShape()
                    .stroke(onMountain ? Theme.ink.opacity(0.45) : Theme.path, style: StrokeStyle(lineWidth: width, lineCap: .round, dash: [0.5, width * 1.8]))
                TrailShape()
                    .trim(from: 0, to: max(drawn, 0.001))
                    .stroke(Theme.trail, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

                ForEach(Array(milestones.enumerated()), id: \.offset) { _, m in
                    let pt = TrailShape.point(at: m.fraction, in: rect)
                    if m.fraction >= 1 {
                        let summit = SummitMarkerView(style: look.summit, label: m.label)
                        summit.position(x: pt.x, y: pt.y - summit.height / 2)
                    } else if look.showsSigns {
                        MilestoneSign(text: m.label)
                            // The sign's post ends on the trail.
                            .position(x: pt.x, y: pt.y - 12.5)
                    }
                }

                // "You are here"
                YouMarker(style: look.marker, size: pinSize)
                    .position(here)

                if let youLabel {
                    Text(youLabel)
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.paper)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.ink, in: Capsule())
                        .fixedSize()
                        // Put the tag on whichever side has more room.
                        .position(x: here.x > rect.midX ? here.x - 50 : here.x + 50, y: here.y)
                }
            }
        }
        .background {
            if onMountain {
                // A little bigger than the trail so the summit marker has sky around it.
                let margin = sceneMargin ?? sceneHeadroom * 0.3
                TrailBackdrop(sky: look.sky, mountain: look.mountain,
                              showsTrees: look.showsTrees, showsClouds: look.showsClouds,
                              top: sceneHeadroom, margin: margin, cornerRadius: sceneCornerRadius)
                    .padding(.horizontal, -margin)
                    .padding(.top, -sceneHeadroom)
                    .padding(.bottom, -margin)
            }
        }
        .onAppear { if animated { animate(to: fraction) } }
        .onChange(of: fraction) { _, newValue in if animated { animate(to: newValue) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trail map")
        .accessibilityValue("\(Int((min(fraction, 1) * 100).rounded(.down))) percent of the way to the summit")
    }

    private func animate(to value: Double) {
        withAnimation(.spring(response: 1.4, dampingFraction: 0.9)) {
            shown = min(max(value, 0), 1)
        }
    }
}

#Preview {
    ZStack {
        Theme.paper.ignoresSafeArea()
        TopoBackground().ignoresSafeArea()
        TrailMap(
            fraction: 0.847,
            milestones: [(0.1, "100"), (0.25, "250"), (0.5, "500"), (0.75, "750"), (1, "1000")],
            youLabel: "You · 847.3"
        )
        .frame(height: 220)
        .padding()
    }
}

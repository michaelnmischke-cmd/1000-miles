import SwiftUI
import UIKit

/// The "Trailhead" look: your year is a hiking trail up a topo map.
/// Full design notes: docs/design-trailhead.md
/// Lives in Shared/ so the app and the widget use the same colors and shapes.
enum Theme {
    // MARK: Colors (light / dark)
    //
    // These follow the color scheme picked in Settings > Customize (Shared/Palettes.swift).
    // Reading them inside a view's body makes that view redraw when the scheme changes.

    /// The color scheme in use.
    static var palette: PaletteColors { Customization.shared.palette.colors }

    /// Screen background, like a paper map.
    static var paper: Color { palette.paper }
    /// Main text and lines.
    static var ink: Color { palette.ink }
    /// Secondary text and small labels.
    static var inkMuted: Color { palette.inkMuted }
    /// Topographic contour lines behind each screen.
    static var contour: Color { palette.contour }
    /// The walked part of the trail, the "you" pin and the app's accent color.
    static var trail: Color { palette.trail }
    /// The part of the trail still ahead (drawn dotted), and dashed dividers.
    static var path: Color { palette.path }
    /// Background of rings and bars.
    static var track: Color { palette.track }
    /// Second accent: ahead of pace, goal rings, high fives.
    static var forest: Color { palette.forest }
    /// Wooden trail-sign plates.
    static var signWood: Color { palette.signWood }
    /// Text on trail signs.
    static var signText: Color { palette.signText }
    /// Trail-blaze yellow: selected tab, progress on wooden signs.
    static var blaze: Color { palette.blaze }
    static var tabBar: Color { palette.tabBar }
    static var tabInactive: Color { palette.tabInactive }

    /// Kept for older call sites: "good" means ahead of pace, "behind" means behind.
    static var good: Color { forest }
    static var behind: Color { trail }

    /// Colors for side-trail goal rings, cycling forest, trail, muted ink.
    static func goalColor(_ index: Int) -> Color {
        [forest, trail, inkMuted][index % 3]
    }

    // MARK: Type

    /// Tall, condensed signage numbers and titles (SF Pro Compressed, heavy).
    /// Use with uppercase text.
    /// Follows the number font picked in Settings > Customize.
    static func display(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        Customization.shared.numberFont.font(size: size, weight: weight)
    }

    /// Kept so existing calls still compile; now uses the trail-sign style.
    static func bigNumber(_ size: CGFloat) -> Font { display(size) }

}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
}

enum SettingsKeys {
    static let goalMiles = "goalMiles"
    static let healthAccessRequested = "healthAccessRequested"
    /// Which group shows up on the Progress screen's trail.
    static let homeGroupId = "homeGroupId"
}

extension Double {
    /// "12.3"
    var milesText: String { formatted(.number.precision(.fractionLength(1))) }
    /// "1,000"
    var wholeText: String { formatted(.number.precision(.fractionLength(0))) }
}

// MARK: - Trail shapes

/// The S-shaped trail that climbs from bottom left to the summit at the top.
/// Drawn in a 264 x 196 design box and stretched to whatever frame it gets.
struct TrailShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 264, sy = rect.height / 196
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(28, 190))
        path.addCurve(to: p(200, 144), control1: p(110, 194), control2: p(210, 176))
        path.addCurve(to: p(58, 96), control1: p(190, 114), control2: p(60, 128))
        path.addCurve(to: p(208, 46), control1: p(56, 64), control2: p(214, 80))
        path.addCurve(to: p(132, 10), control1: p(204, 22), control2: p(150, 18))
        return path
    }

    /// The point on the trail at a fraction from 0 (start) to 1 (summit).
    static func point(at fraction: Double, in rect: CGRect) -> CGPoint {
        let f = min(max(fraction, 0.0005), 1)
        let full = TrailShape().path(in: rect)
        return full.trimmedPath(from: 0, to: f).currentPoint ?? CGPoint(x: rect.minX, y: rect.maxY)
    }
}

/// Wavy contour lines, like a topographic map, drawn behind a screen.
/// Settings > Customize can swap them for a map grid or nothing.
struct TopoBackground: View {
    var lineCount = 12

    var body: some View {
        // Read these here, not inside the Canvas, so a new choice redraws the lines.
        let lineColor = Theme.contour
        let style = Customization.shared.mapBackground
        Canvas { context, size in
            switch style {
            case .plain:
                break
            case .grid:
                let gap: CGFloat = 28
                var x: CGFloat = gap / 2
                while x < size.width {
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: 0))
                    line.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(line, with: .color(lineColor), lineWidth: 0.75)
                    x += gap
                }
                var y: CGFloat = gap / 2
                while y < size.height {
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(line, with: .color(lineColor), lineWidth: 0.75)
                    y += gap
                }
            case .contours:
                let gap = size.height / CGFloat(lineCount)
                for i in 0..<lineCount {
                    let y = gap * (CGFloat(i) + 0.6)
                    let w = size.width
                    var line = Path()
                    line.move(to: CGPoint(x: -20, y: y + 20))
                    line.addCurve(to: CGPoint(x: w * 0.68, y: y - 10),
                                  control1: CGPoint(x: w * 0.23, y: y - 30),
                                  control2: CGPoint(x: w * 0.45, y: y + 40))
                    line.addCurve(to: CGPoint(x: w + 20, y: y - 20),
                                  control1: CGPoint(x: w * 0.85, y: y - 40),
                                  control2: CGPoint(x: w * 0.95, y: y + 10))
                    context.stroke(line, with: .color(lineColor), lineWidth: 1)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A small wooden sign on a post, used for milestones on the trail.
struct MilestoneSign: View {
    let text: String
    var isSummit = false

    var body: some View {
        VStack(spacing: 0) {
            Text(text)
                .font(.system(size: 8, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Theme.signText)
                .padding(.horizontal, 4)
                .frame(minWidth: 28, minHeight: 13)
                .background(isSummit ? Theme.trail : Theme.signWood, in: RoundedRectangle(cornerRadius: 2))
            Rectangle()
                .fill(Theme.signWood)
                .frame(width: 1.5, height: 12)
        }
    }
}

// MARK: - Cards

/// A wooden trail-sign plate with a cream inset border.
struct SignPlateStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Theme.signText)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.signWood, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Theme.signText, lineWidth: 1.5)
                    .padding(3)
            )
    }
}

/// A plain section on the map: no box, just padding and a dashed rule on top.
struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { DashedRule() }
    }
}

/// A 1 pt dashed divider in the trail's dotted color.
struct DashedRule: View {
    var body: some View {
        Line()
            .stroke(Theme.path, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(height: 1)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

/// Small uppercase label above a section, like "DAY 319 · 2026 TRAIL".
struct Eyebrow: View {
    let text: String
    var color: Color = Theme.inkMuted

    init(_ text: String, color: Color = Theme.inkMuted) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
    func signPlate() -> some View { modifier(SignPlateStyle()) }
}

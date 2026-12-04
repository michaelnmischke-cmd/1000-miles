import SwiftUI

// The optional mountain picture behind the trail, and the markers on it.
// Choices come from Settings > Customize (see Customization.swift).

/// Sky, sun or moon, clouds, a mountain and pine trees, drawn in the same
/// 264 x 196 design box as `TrailShape` so the trail always sits on the slope.
struct TrailBackdrop: View {
    var sky: SkyTime
    var mountain: MountainStyle
    var showsTrees: Bool
    var showsClouds: Bool
    /// Extra room around the trail's box: sky above, a margin on the sides and below.
    var top: CGFloat = 0
    var margin: CGFloat = 0
    var cornerRadius: CGFloat = 14

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Colors are read here so the picture redraws when the color scheme changes.
        let near = Theme.track
        let far = Theme.contour
        let shade = Theme.ink.opacity(0.10)
        let treeColor = Theme.forest
        let trunk = Theme.signWood
        let sky = self.sky.resolved()
        let dim = colorScheme == .dark && sky != .night
        let (sunX, sunY, sunColor) = Self.sun(sky)

        Canvas { context, size in
            // Map the 264 x 196 design box onto the trail's own box inside the margins.
            let sx = (size.width - margin * 2) / 264, sy = (size.height - top - margin) / 196
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                // Shapes that touch the box's edges carry on into the margins.
                let ex = x == 0 ? -60 : (x == 264 ? 324 : x)
                let ey = y == 196 ? 260 : y
                return CGPoint(x: margin + ex * sx, y: top + ey * sy)
            }
            func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
                var path = Path()
                path.move(to: p(points[0].0, points[0].1))
                for pt in points.dropFirst() { path.addLine(to: p(pt.0, pt.1)) }
                path.closeSubpath()
                return path
            }
            let full = CGRect(origin: .zero, size: size)

            // Sky
            let colors = Self.skyColors(sky)
            context.fill(Path(full), with: .linearGradient(
                Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            // Stars
            if sky == .night {
                for (x, y, r) in Self.stars {
                    let c = p(x, y)
                    context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                                 with: .color(.white.opacity(0.8)))
                }
            }

            // Sun or moon
            let r = 11 * min(sx, sy)
            let sunCenter = p(sunX, sunY)
            let sun = CGRect(x: sunCenter.x - r, y: sunCenter.y - r, width: r * 2, height: r * 2)
            if sky != .night {
                context.fill(Path(ellipseIn: sun.insetBy(dx: -r * 0.7, dy: -r * 0.7)), with: .color(sunColor.opacity(0.25)))
            }
            context.fill(Path(ellipseIn: sun), with: .color(sunColor))
            if sky == .night {
                // A crescent: cover part of the moon with sky.
                context.fill(Path(ellipseIn: sun.offsetBy(dx: r * 0.55, dy: -r * 0.3)), with: .color(colors[0]))
            }

            // Far ridge, then clouds, then the mountain with the trail on it
            context.fill(polygon([(0, 196), (0, 80), (26, 56), (50, 70), (78, 50), (100, 64), (170, 40),
                                  (204, 16), (232, 30), (264, 22), (264, 196)]),
                         with: .color(far))

            if showsClouds {
                let cloud = Color.white.opacity(sky == .night ? 0.18 : 0.85)
                for (x, y, w) in [(CGFloat(58), CGFloat(30), CGFloat(34)), (176, 12, 28), (240, 62, 24)] {
                    let h = w * 0.32
                    for (dx, dy, s) in [(CGFloat(0), CGFloat(0), CGFloat(1)), (w * 0.28, -h * 0.45, 0.7), (-w * 0.25, -h * 0.2, 0.6)] {
                        let cw = w * s * sx, ch = h * 1.4 * s * sy
                        let c = p(x + dx, y + dy)
                        context.fill(Path(ellipseIn: CGRect(x: c.x - cw / 2, y: c.y - ch / 2, width: cw, height: ch)),
                                     with: .color(cloud))
                    }
                }
            }

            switch mountain {
            case .hills:
                var hill = Path()
                hill.move(to: p(0, 196))
                hill.addLine(to: p(0, 110))
                hill.addCurve(to: p(132, 6), control1: p(40, 60), control2: p(90, 6))
                hill.addCurve(to: p(264, 90), control1: p(180, 6), control2: p(230, 40))
                hill.addLine(to: p(264, 196))
                hill.closeSubpath()
                context.fill(hill, with: .color(near))
                var front = Path()
                front.move(to: p(0, 196))
                front.addLine(to: p(0, 170))
                front.addCurve(to: p(264, 160), control1: p(80, 150), control2: p(180, 190))
                front.addLine(to: p(264, 196))
                front.closeSubpath()
                context.fill(front, with: .color(shade))
            case .peak, .snowy:
                let ridge: [(CGFloat, CGFloat)] = [
                    (0, 196), (0, 118), (22, 100), (48, 74), (70, 62), (96, 34), (116, 22), (132, 4),
                    (150, 10), (176, 14), (200, 18), (220, 30), (240, 44), (264, 52), (264, 196),
                ]
                context.fill(polygon(ridge), with: .color(near))
                // Shadowed east face
                context.fill(polygon([(132, 4), (150, 10), (176, 14), (200, 18), (220, 30), (240, 44), (264, 52),
                                      (264, 196), (200, 196), (176, 110), (150, 60)]),
                             with: .color(shade))
                if mountain == .snowy {
                    context.fill(polygon([(92, 38), (116, 22), (132, 4), (150, 10), (176, 14), (200, 18), (212, 25),
                                          (198, 30), (184, 24), (170, 30), (156, 22), (142, 32), (130, 22),
                                          (118, 36), (106, 32)]),
                                 with: .color(Color.white.opacity(sky == .night ? 0.75 : 0.92)))
                }
            }

            // Pine trees, placed where the trail doesn't go
            if showsTrees {
                for (x, y, h) in Self.trees {
                    let w = h * 0.62
                    let base = p(x, y)
                    context.fill(Path(CGRect(x: base.x - 1.2, y: base.y - 3, width: 2.4, height: 4)), with: .color(trunk))
                    for tier in 0..<3 {
                        let t = CGFloat(tier)
                        let tierTop = base.y + (-h + t * h * 0.24) * sy
                        let bottom = base.y + (-h * 0.42 + t * h * 0.24) * sy
                        let half = w * (0.55 + t * 0.22) / 2 * sx
                        var tri = Path()
                        tri.move(to: CGPoint(x: base.x, y: tierTop))
                        tri.addLine(to: CGPoint(x: base.x + half, y: bottom))
                        tri.addLine(to: CGPoint(x: base.x - half, y: bottom))
                        tri.closeSubpath()
                        context.fill(tri, with: .color(treeColor))
                    }
                }
            }

            if dim {
                context.fill(Path(full), with: .color(.black.opacity(0.22)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Where the sun (or moon) is, and its color.
    private static func sun(_ sky: SkyTime) -> (CGFloat, CGFloat, Color) {
        switch sky {
        case .dawn: return (44, 62, Color(hex: 0xFFD7A8))
        case .sunset: return (226, 70, Color(hex: 0xFFB36B))
        case .night: return (222, 26, Color(hex: 0xF4F1E0))
        default: return (218, 28, Color(hex: 0xFFE9A6))
        }
    }

    static func skyColors(_ sky: SkyTime) -> [Color] {
        switch sky {
        case .dawn: [Color(hex: 0x8FA6CF), Color(hex: 0xF6C6A8)]
        case .sunset: [Color(hex: 0x4A3F86), Color(hex: 0xF08A5D)]
        case .night: [Color(hex: 0x0B1530), Color(hex: 0x2A3A66)]
        default: [Color(hex: 0x7FB8E6), Color(hex: 0xDCEEF8)]
        }
    }

    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (14, 14, 0.9), (40, 30, 0.7), (66, 10, 1.1), (92, 24, 0.7), (110, 8, 0.8), (160, 10, 0.9),
        (186, 6, 0.7), (246, 10, 0.9), (250, 44, 0.7), (20, 48, 0.8), (150, 30, 0.6), (82, 42, 0.6),
    ]

    /// (x, base y, height) in the design box.
    private static let trees: [(CGFloat, CGFloat, CGFloat)] = [
        (10, 156, 20), (24, 168, 24), (8, 182, 18), (236, 176, 22), (252, 166, 26), (248, 190, 18), (226, 192, 16),
    ]
}

/// The "you are here" marker: a pin, or a little figure in a circle.
struct YouMarker: View {
    var style: TrailMarker
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.trail.opacity(0.25))
                .frame(width: badgeSize * 1.6, height: badgeSize * 1.6)
            if let symbol = style.symbol {
                Circle()
                    .fill(Theme.trail)
                    .overlay(Circle().strokeBorder(.white, lineWidth: max(size / 7, 1.5)))
                    .frame(width: badgeSize, height: badgeSize)
                Image(systemName: symbol)
                    .font(.system(size: badgeSize * 0.52, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle()
                    .fill(Theme.trail)
                    .overlay(Circle().strokeBorder(.white, lineWidth: max(size / 6, 1.5)))
                    .frame(width: size, height: size)
            }
        }
    }

    /// Figures need a bigger circle than the plain pin to be readable.
    private var badgeSize: CGFloat { style.symbol == nil ? size * 1.2 : size * 1.75 }
}

/// What stands at the summit: the wooden sign with the goal, a flag, or a star.
/// Placed so its base sits on the trail's end point.
struct SummitMarkerView: View {
    var style: SummitMarker
    var label: String

    var body: some View {
        switch style {
        case .sign:
            MilestoneSign(text: label, isSummit: true)
        case .flag:
            HStack(alignment: .top, spacing: 0) {
                Rectangle()
                    .fill(Theme.signWood)
                    .frame(width: 1.8, height: 26)
                Image(systemName: "flag.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.trail)
                    .scaleEffect(x: 1.2, y: 1)
                    .offset(x: -2, y: -1)
                    .frame(width: 18, alignment: .leading)
            }
            // Pole sits on the trail; the flag waves to the right.
            .offset(x: 9)
        case .star:
            VStack(spacing: 0) {
                Image(systemName: "star.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.signText)
                    .frame(width: 22, height: 22)
                    .background(Theme.trail, in: Circle())
                Rectangle()
                    .fill(Theme.signWood)
                    .frame(width: 1.5, height: 4)
            }
        }
    }

    /// Height of the marker, so the caller can lift it to stand on the trail.
    var height: CGFloat {
        switch style {
        case .sign: 25
        case .flag: 26
        case .star: 26
        }
    }
}

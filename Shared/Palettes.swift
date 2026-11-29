import SwiftUI
import UIKit

/// The color schemes people can pick in Settings > Customize.
/// Every scheme fills the same tokens as the original Trailhead look
/// (see docs/design-trailhead.md), each with a light and a dark version.
enum ColorPalette: String, CaseIterable, Identifiable {
    case trailhead, glacier, canyon, autumn, aurora, blossom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .trailhead: "Trailhead"
        case .glacier: "Glacier"
        case .canyon: "Canyon"
        case .autumn: "Autumn"
        case .aurora: "Aurora"
        case .blossom: "Blossom"
        }
    }

    var subtitle: String {
        switch self {
        case .trailhead: "Forest green and trail red"
        case .glacier: "Icy blues and slate"
        case .canyon: "Sandstone and terracotta"
        case .autumn: "Maple red and gold"
        case .aurora: "Violet night and teal"
        case .blossom: "Cherry pink and leaf green"
        }
    }

    var colors: PaletteColors { Self.cache[self]! }

    private static let cache: [ColorPalette: PaletteColors] =
        Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.makeColors()) })

    private func makeColors() -> PaletteColors {
        switch self {
        case .trailhead:
            PaletteColors(
                paper: (0xE4EADF, 0x0F1813), ink: (0x1C2A22, 0xE4EADF), inkMuted: (0x5C6E61, 0x8FA596),
                contour: (0xB4C3B1, 0x1F3027), trail: (0xC8452C, 0xFF6B4A), path: (0x9FB0A3, 0x3D5246),
                track: (0xC9D3C4, 0x24372D), forest: (0x2F5D46, 0x7FC79B), signWood: (0x3E2A1F, 0x4A3324),
                signText: (0xF1E6C8, 0xF1E6C8), blaze: (0xF2C14E, 0xF2C14E),
                tabBar: (0x1C2A22, 0x070D0A), tabInactive: (0x9DB2A3, 0x6F8577))
        case .glacier:
            PaletteColors(
                paper: (0xE3EBF0, 0x0D151C), ink: (0x17252F, 0xE3EBF0), inkMuted: (0x566A78, 0x8EA3B2),
                contour: (0xB3C4D0, 0x1C2B37), trail: (0x2B6CB0, 0x5AA9F0), path: (0x9DB0BE, 0x3A4E5E),
                track: (0xC5D2DB, 0x22333F), forest: (0x2F7472, 0x7CCFC8), signWood: (0x2C3A47, 0x33475A),
                signText: (0xEEF3F6, 0xEEF3F6), blaze: (0xF4D35E, 0xF4D35E),
                tabBar: (0x17252F, 0x060B10), tabInactive: (0x98AEBE, 0x6B8292))
        case .canyon:
            PaletteColors(
                paper: (0xF1E7D8, 0x1A130E), ink: (0x3A2618, 0xF1E7D8), inkMuted: (0x7D6450, 0xB39A84),
                contour: (0xD9C6AC, 0x30241A), trail: (0xC2562A, 0xF08A4B), path: (0xBFA88E, 0x5A4634),
                track: (0xDECDB6, 0x33271C), forest: (0x5E7A4B, 0xA9C98F), signWood: (0x6B3E26, 0x5A3420),
                signText: (0xF8EBD3, 0xF8EBD3), blaze: (0xE9B44C, 0xE9B44C),
                tabBar: (0x3A2618, 0x0E0906), tabInactive: (0xC1A88E, 0x8A715C))
        case .autumn:
            PaletteColors(
                paper: (0xEFE6DA, 0x17110D), ink: (0x2D1E17, 0xEFE6DA), inkMuted: (0x6E5A4C, 0xA89383),
                contour: (0xD2C2AE, 0x2C211A), trail: (0xB5341F, 0xF2643E), path: (0xB3A08C, 0x4F3F33),
                track: (0xD9CBB9, 0x2E241D), forest: (0x8A5E0F, 0xE0AE4A), signWood: (0x4A2A1A, 0x4F2E1D),
                signText: (0xF4E3C3, 0xF4E3C3), blaze: (0xF2A93B, 0xF2A93B),
                tabBar: (0x2D1E17, 0x0B0806), tabInactive: (0xB9A493, 0x7E6A5B))
        case .aurora:
            PaletteColors(
                paper: (0xE6E4F0, 0x0E0C1A), ink: (0x1F1B33, 0xE6E4F0), inkMuted: (0x5F5A7A, 0x9A94B8),
                contour: (0xBEB9D6, 0x211D38), trail: (0x6B4FD8, 0x9D86FF), path: (0xA7A2C2, 0x3D3760),
                track: (0xCCC8E0, 0x25213F), forest: (0x1B7F70, 0x5FE0C3), signWood: (0x2A2448, 0x302A55),
                signText: (0xECE8FF, 0xECE8FF), blaze: (0x7CF5D3, 0x7CF5D3),
                tabBar: (0x1F1B33, 0x06050D), tabInactive: (0xA49FC2, 0x6E688F))
        case .blossom:
            PaletteColors(
                paper: (0xF6E9EC, 0x1A1013), ink: (0x3A1F29, 0xF6E9EC), inkMuted: (0x80606C, 0xBB9AA6),
                contour: (0xE2C9D0, 0x33202A), trail: (0xD14874, 0xFF7FA6), path: (0xC9AEB7, 0x5C4049),
                track: (0xE8D3D9, 0x36232B), forest: (0x4F7D4D, 0x9DD29A), signWood: (0x5A2E3E, 0x5E3242),
                signText: (0xFBEDEF, 0xFBEDEF), blaze: (0xF6C453, 0xF6C453),
                tabBar: (0x3A1F29, 0x0D0709), tabInactive: (0xC7A7B2, 0x8E6E7A))
        }
    }
}

/// One color scheme's colors, each switching automatically between light and dark.
struct PaletteColors {
    typealias Pair = (light: UInt32, dark: UInt32)

    let paper, ink, inkMuted, contour, trail, path, track, forest, signWood, signText, blaze, tabBar, tabInactive: Color

    init(paper: Pair, ink: Pair, inkMuted: Pair, contour: Pair, trail: Pair, path: Pair,
         track: Pair, forest: Pair, signWood: Pair, signText: Pair, blaze: Pair,
         tabBar: Pair, tabInactive: Pair) {
        self.paper = Self.dynamic(paper)
        self.ink = Self.dynamic(ink)
        self.inkMuted = Self.dynamic(inkMuted)
        self.contour = Self.dynamic(contour)
        self.trail = Self.dynamic(trail)
        self.path = Self.dynamic(path)
        self.track = Self.dynamic(track)
        self.forest = Self.dynamic(forest)
        self.signWood = Self.dynamic(signWood)
        self.signText = Self.dynamic(signText)
        self.blaze = Self.dynamic(blaze)
        self.tabBar = Self.dynamic(tabBar)
        self.tabInactive = Self.dynamic(tabInactive)
    }

    private static func dynamic(_ pair: Pair) -> Color {
        Color(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? pair.dark : pair.light)
        })
    }
}

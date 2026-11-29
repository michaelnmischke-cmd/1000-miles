import SwiftUI
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Everything the user can change in Settings > Customize: the color scheme,
/// light/dark, and the details of the trail picture on the Progress screen.
///
/// Saved in the App Group's UserDefaults so the widget can read the same choices.
/// Until the App Group capability is switched on in Xcode (needs the paid Apple
/// developer account), the suite falls back to the app's own storage: the app
/// still remembers everything, and the widget simply uses the default look.
@Observable
final class Customization {
    static let shared = Customization()

    /// Same id as the Watch targets use.
    static let appGroupID = "group.app.thousandmiles"
    static let defaults = UserDefaults(suiteName: appGroupID) ?? .standard

    var palette: ColorPalette = .trailhead { didSet { save(palette.rawValue, Keys.palette) } }
    var appearance: AppearanceMode = .system { didSet { save(appearance.rawValue, Keys.appearance) } }
    var backdrop: SceneBackdrop = .map { didSet { save(backdrop.rawValue, Keys.backdrop) } }
    var sky: SkyTime = .auto { didSet { save(sky.rawValue, Keys.sky) } }
    var mountain: MountainStyle = .peak { didSet { save(mountain.rawValue, Keys.mountain) } }
    var showsTrees = true { didSet { save(showsTrees, Keys.trees) } }
    var showsClouds = true { didSet { save(showsClouds, Keys.clouds) } }
    var showsSigns = true { didSet { save(showsSigns, Keys.signs) } }
    var marker: TrailMarker = .dot { didSet { save(marker.rawValue, Keys.marker) } }
    var summit: SummitMarker = .sign { didSet { save(summit.rawValue, Keys.summit) } }

    @ObservationIgnored private var isLoading = false

    private init() { reload() }

    /// Reads the saved choices again. The widget calls this before each refresh.
    func reload() {
        let d = Self.defaults
        isLoading = true
        defer { isLoading = false }
        palette = ColorPalette(rawValue: d.string(forKey: Keys.palette) ?? "") ?? .trailhead
        appearance = AppearanceMode(rawValue: d.string(forKey: Keys.appearance) ?? "") ?? .system
        backdrop = SceneBackdrop(rawValue: d.string(forKey: Keys.backdrop) ?? "") ?? .map
        sky = SkyTime(rawValue: d.string(forKey: Keys.sky) ?? "") ?? .auto
        mountain = MountainStyle(rawValue: d.string(forKey: Keys.mountain) ?? "") ?? .peak
        showsTrees = d.object(forKey: Keys.trees) as? Bool ?? true
        showsClouds = d.object(forKey: Keys.clouds) as? Bool ?? true
        showsSigns = d.object(forKey: Keys.signs) as? Bool ?? true
        marker = TrailMarker(rawValue: d.string(forKey: Keys.marker) ?? "") ?? .dot
        summit = SummitMarker(rawValue: d.string(forKey: Keys.summit) ?? "") ?? .sign
    }

    /// Back to the original Trailhead look.
    func reset() {
        palette = .trailhead
        appearance = .system
        backdrop = .map
        sky = .auto
        mountain = .peak
        showsTrees = true
        showsClouds = true
        showsSigns = true
        marker = .dot
        summit = .sign
    }

    private func save(_ value: Any, _ key: String) {
        guard !isLoading else { return }
        Self.defaults.set(value, forKey: key)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    private enum Keys {
        static let palette = "custom.palette"
        static let appearance = "custom.appearance"
        static let backdrop = "custom.backdrop"
        static let sky = "custom.sky"
        static let mountain = "custom.mountain"
        static let trees = "custom.trees"
        static let clouds = "custom.clouds"
        static let signs = "custom.signs"
        static let marker = "custom.marker"
        static let summit = "custom.summit"
    }
}

// MARK: - Choices

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
    /// Nil follows the iPhone's own setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// What's drawn behind the trail.
enum SceneBackdrop: String, CaseIterable, Identifiable {
    /// The original look: just the trail on the topo-map background.
    case map
    /// A mountain with sky, sun or moon, clouds and trees.
    case mountain
    var id: String { rawValue }
    var title: String { self == .map ? "Trail map" : "Mountain" }
}

enum SkyTime: String, CaseIterable, Identifiable {
    /// Follows the clock: dawn, day, sunset or night.
    case auto, dawn, day, sunset, night
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: "Match the clock"
        case .dawn: "Sunrise"
        case .day: "Daytime"
        case .sunset: "Sunset"
        case .night: "Night"
        }
    }
    var symbol: String {
        switch self {
        case .auto: "clock"
        case .dawn: "sunrise.fill"
        case .day: "sun.max.fill"
        case .sunset: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }

    /// The actual sky to draw right now.
    func resolved(at date: Date = Date()) -> SkyTime {
        guard self == .auto else { return self }
        switch Calendar.current.component(.hour, from: date) {
        case 5..<8: return .dawn
        case 8..<17: return .day
        case 17..<20: return .sunset
        default: return .night
        }
    }
}

enum MountainStyle: String, CaseIterable, Identifiable {
    case peak, snowy, hills
    var id: String { rawValue }
    var title: String {
        switch self {
        case .peak: "Rocky peak"
        case .snowy: "Snowy peak"
        case .hills: "Rolling hills"
        }
    }
}

/// The "you are here" marker on the trail.
enum TrailMarker: String, CaseIterable, Identifiable {
    case dot, hiker, walker, runner, dog
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dot: "Pin"
        case .hiker: "Hiker"
        case .walker: "Walker"
        case .runner: "Runner"
        case .dog: "Dog"
        }
    }
    /// SF Symbol shown inside the marker; nil is the plain pin.
    var symbol: String? {
        switch self {
        case .dot: nil
        case .hiker: "figure.hiking"
        case .walker: "figure.walk"
        case .runner: "figure.run"
        case .dog: "dog.fill"
        }
    }
}

/// What stands at the top of the trail.
enum SummitMarker: String, CaseIterable, Identifiable {
    case sign, flag, star
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sign: "Sign"
        case .flag: "Flag"
        case .star: "Star"
        }
    }
    var symbol: String {
        switch self {
        case .sign: "signpost.right.fill"
        case .flag: "flag.fill"
        case .star: "star.fill"
        }
    }
}

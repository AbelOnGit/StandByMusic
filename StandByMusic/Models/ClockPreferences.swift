import Combine
import SwiftUI
import UIKit

enum StandByPage: String {
    case music
    case clock
    case about

    var tabIndex: Int {
        switch self {
        case .music: return 0
        case .clock: return 1
        case .about: return 2
        }
    }

    static func page(forTabIndex index: Int) -> StandByPage {
        switch index {
        case 1: return .clock
        case 2: return .about
        default: return .music
        }
    }
}

enum StandByClockStyle: String, CaseIterable, Codable, Identifiable {
    case digital
    case analog
    case world
    case float

    var id: String { rawValue }

    var title: String {
        switch self {
        case .digital: return "Digital"
        case .analog: return "Analog"
        case .world: return "World"
        case .float: return "Float"
        }
    }

    var symbol: String {
        switch self {
        case .digital: return "clock.digital"
        case .analog: return "clock"
        case .world: return "globe.americas.fill"
        case .float: return "circle.hexagongrid.fill"
        }
    }
}

enum ClockFontStyle: String, CaseIterable, Codable, Identifiable {
    case system
    case rounded
    case serif
    case monospaced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        case .monospaced: return "Mono"
        }
    }

    var design: Font.Design {
        switch self {
        case .system: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        }
    }
}

enum ClockBackgroundStyle: String, CaseIterable, Codable, Identifiable {
    case artwork
    case black
    case solid
    case gradient

    var id: String { rawValue }

    var title: String {
        switch self {
        case .artwork: return "Album colors"
        case .black: return "Black"
        case .solid: return "Solid"
        case .gradient: return "Gradient"
        }
    }
}

struct ClockRGB: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: 1)
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = min(1, max(0, red))
        self.green = min(1, max(0, green))
        self.blue = min(1, max(0, blue))
    }

    init(color: Color) {
        let uiColor = UIColor(color)
        var red: CGFloat = 1
        var green: CGFloat = 1
        var blue: CGFloat = 1
        var alpha: CGFloat = 1
        if uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            self.init(red: Double(red), green: Double(green), blue: Double(blue))
        } else {
            self.init(red: 1, green: 1, blue: 1)
        }
    }
}

struct ClockStyleSettings: Codable, Equatable {
    var fontStyle: ClockFontStyle = .system
    var weight: Double = 0.78
    var width: Double = 0
    var size: Double = 1
    var uses24HourTime = false
    var showsSeconds = false
    var showsDate = true
    var backgroundStyle: ClockBackgroundStyle = .artwork
    var backgroundColor = ClockRGB(red: 0.25, green: 0.12, blue: 0.31)
    var clockColor = ClockRGB(red: 0.91, green: 0.72, blue: 0.91)

    var fontWeight: Font.Weight {
        switch weight {
        case ..<0.16: return .ultraLight
        case ..<0.32: return .light
        case ..<0.48: return .regular
        case ..<0.64: return .medium
        case ..<0.80: return .semibold
        case ..<0.93: return .bold
        default: return .heavy
        }
    }
}

@MainActor
final class ClockPreferencesStore: ObservableObject {
    @Published private(set) var styles: [StandByClockStyle: ClockStyleSettings]
    @Published var nightModeEnabled: Bool {
        didSet { defaults.set(nightModeEnabled, forKey: "clockNightModeEnabled") }
    }
    @Published var nightStartHour: Int {
        didSet { defaults.set(nightStartHour, forKey: "clockNightStartHour") }
    }

    private let defaults: UserDefaults
    private let storageKey = "standByClockStyleSettings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        nightModeEnabled = defaults.object(forKey: "clockNightModeEnabled") as? Bool ?? true
        let storedHour = defaults.object(forKey: "clockNightStartHour") as? Int ?? 22
        nightStartHour = min(23, max(0, storedHour))
        if let data = defaults.data(forKey: storageKey) {
            if let decoded = try? JSONDecoder().decode([StandByClockStyle: ClockStyleSettings].self, from: data) {
                styles = decoded
            } else if let previous = try? JSONDecoder().decode([LegacyStandByClockStyle: ClockStyleSettings].self, from: data) {
                var migrated: [StandByClockStyle: ClockStyleSettings] = [:]
                for (oldStyle, settings) in previous {
                    if let style = StandByClockStyle(rawValue: oldStyle.rawValue) {
                        migrated[style] = settings
                    }
                }
                styles = migrated
            } else {
                styles = [:]
            }
        } else {
            styles = [:]
        }
    }

    func settings(for style: StandByClockStyle) -> ClockStyleSettings {
        styles[style] ?? ClockStyleSettings()
    }

    func update(_ style: StandByClockStyle, _ change: (inout ClockStyleSettings) -> Void) {
        var current = settings(for: style)
        change(&current)
        styles[style] = current
        save()
    }

    func replaceAll(with newStyles: [StandByClockStyle: ClockStyleSettings]) {
        styles = newStyles
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(styles) else {
            return
        }
        defaults.set(data, forKey: storageKey)
    }
}

private enum LegacyStandByClockStyle: String, Codable {
    case digital
    case analog
    case world
    case solar
    case float
}

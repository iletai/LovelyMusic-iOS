import SwiftUI

enum AppearanceMode: String, CaseIterable {
    case system, light, dark, pureBlack

    var displayName: String {
        switch self {
        case .system: String(localized: "System")
        case .light: String(localized: "Light")
        case .dark: String(localized: "Dark")
        case .pureBlack: String(localized: "Pure Black")
        }
    }

    var icon: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        case .pureBlack: "moon.stars.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark, .pureBlack: .dark
        }
    }
}

@MainActor @Observable
final class ThemeManager {
    private static let userDefaultsKey = "appearanceMode"

    var appearanceMode: AppearanceMode = .system {
        didSet { UserDefaults.standard.set(appearanceMode.rawValue, forKey: Self.userDefaultsKey) }
    }

    init() {
        self.appearanceMode = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: Self.userDefaultsKey) ?? "system") ?? .system
    }

    var preferredColorScheme: ColorScheme? {
        appearanceMode.colorScheme
    }

    var isPureBlack: Bool {
        appearanceMode == .pureBlack
    }
}

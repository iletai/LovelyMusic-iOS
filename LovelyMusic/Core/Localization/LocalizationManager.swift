import Foundation
import SwiftUI

@MainActor @Observable
final class LocalizationManager {
    enum Language: String, CaseIterable, Identifiable {
        case english = "en"
        case japanese = "ja"
        case vietnamese = "vi"

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .english: "English"
            case .japanese: "日本語"
            case .vietnamese: "Tiếng Việt"
            }
        }

        var flag: String {
            switch self {
            case .english: "🇺🇸"
            case .japanese: "🇯🇵"
            case .vietnamese: "🇻🇳"
            }
        }

    }

    @ObservationIgnored
    private static let defaultsKey = "appLanguage"

    var currentLanguage: Language {
        didSet {
            guard oldValue != currentLanguage else { return }
            UserDefaults.standard.set(currentLanguage.rawValue, forKey: Self.defaultsKey)
            locale = Locale(identifier: currentLanguage.rawValue)
            refreshToken = UUID()
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    private(set) var locale: Locale
    private(set) var refreshToken: UUID = UUID()

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey) ?? "en"
        let lang = Language(rawValue: saved) ?? .english
        self.currentLanguage = lang
        self.locale = Locale(identifier: lang.rawValue)
    }

    func localizedString(_ key: String.LocalizationValue) -> String {
        let langCode = currentLanguage.rawValue
        guard let path = Bundle.main.path(forResource: langCode, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return String(localized: key)
        }
        return String(localized: key, bundle: bundle)
    }
}

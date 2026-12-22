import Foundation
import UIKit

enum SleepTimerOption: String, CaseIterable {
    case off, min15, min30, min45, min60, endOfTrack

    var displayName: String {
        switch self {
        case .off: return String(localized: "Off")
        case .min15: return String(localized: "15 minutes")
        case .min30: return String(localized: "30 minutes")
        case .min45: return String(localized: "45 minutes")
        case .min60: return String(localized: "1 hour")
        case .endOfTrack: return String(localized: "End of Track")
        }
    }
}

enum LyricsFontSize: String, CaseIterable {
    case small, medium, large

    var displayName: String {
        switch self {
        case .small: return String(localized: "Small")
        case .medium: return String(localized: "Medium")
        case .large: return String(localized: "Large")
        }
    }
}

@MainActor @Observable
final class SettingsViewModel {
    private let defaults = UserDefaults.standard

    var sleepTimer: SleepTimerOption = .off {
        didSet { defaults.set(sleepTimer.rawValue, forKey: "sleepTimer") }
    }

    var persistentQueue: Bool = false {
        didSet { defaults.set(persistentQueue, forKey: "persistentQueue") }
    }

    var showLyricsAutomatically: Bool = false {
        didSet { defaults.set(showLyricsAutomatically, forKey: "showLyricsAutomatically") }
    }

    var lyricsFontSize: LyricsFontSize = .medium {
        didSet { defaults.set(lyricsFontSize.rawValue, forKey: "lyricsFontSize") }
    }

    var showLyricsTranslation: Bool = true {
        didSet { defaults.set(showLyricsTranslation, forKey: "showLyricsTranslation") }
    }

    var pauseListenHistory: Bool = false {
        didSet {
            defaults.set(pauseListenHistory, forKey: "pauseListenHistory")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    var pauseSearchHistory: Bool = false {
        didSet {
            defaults.set(pauseSearchHistory, forKey: "pauseSearchHistory")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    var hideExplicitContent: Bool = false {
        didSet {
            defaults.set(hideExplicitContent, forKey: "hideExplicitContent")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    var disableScreenshots: Bool = false {
        didSet {
            defaults.set(disableScreenshots, forKey: "disableScreenshots")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    private(set) var cacheSize: String = ""
    var isClearingCache = false
    var showCacheCleared = false
    var showListenHistoryCleared = false
    var showSearchHistoryCleared = false

    var showClearListenHistoryAlert = false
    var showClearSearchHistoryAlert = false
    var showClearCacheAlert = false
    var showResetAllAlert = false
    var showResetAllCompleted = false

    init() {
        sleepTimer = SleepTimerOption(rawValue: defaults.string(forKey: "sleepTimer") ?? "off") ?? .off
        persistentQueue = defaults.bool(forKey: "persistentQueue")
        pauseListenHistory = defaults.bool(forKey: "pauseListenHistory")
        pauseSearchHistory = defaults.bool(forKey: "pauseSearchHistory")
        hideExplicitContent = defaults.bool(forKey: "hideExplicitContent")
        disableScreenshots = defaults.bool(forKey: "disableScreenshots")
        showLyricsAutomatically = defaults.bool(forKey: "showLyricsAutomatically")
        lyricsFontSize = LyricsFontSize(rawValue: defaults.string(forKey: "lyricsFontSize") ?? "medium") ?? .medium
        showLyricsTranslation = defaults.object(forKey: "showLyricsTranslation") as? Bool ?? true
    }

    func updateCacheSize() {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        cacheSize = formatter.string(fromByteCount: Int64(URLCache.shared.currentDiskUsage))
    }

    func clearListenHistory() {
        defaults.removeObject(forKey: "recently_played")
        NotificationCenter.default.post(name: .recentlyPlayedChanged, object: nil)
        flash(\.showListenHistoryCleared)
    }

    func clearSearchHistory() {
        defaults.removeObject(forKey: "search_history")
        NotificationCenter.default.post(name: .settingsChanged, object: nil)
        flash(\.showSearchHistoryCleared)
    }

    func clearCache() {
        URLCache.shared.removeAllCachedResponses()
        updateCacheSize()
        flash(\.showCacheCleared)
    }

    /// Resets all user-facing app settings to their defaults.
    /// Does NOT clear history or playlists — those have dedicated destructive actions.
    func resetAllSettings() {
        let keys = [
            "sleepTimer", "persistentQueue", "pauseListenHistory", "pauseSearchHistory",
            "hideExplicitContent", "disableScreenshots", "showLyricsAutomatically",
            "lyricsFontSize", "showLyricsTranslation", "playbackSpeed", "shuffleEnabled", "repeatMode",
        ]
        keys.forEach { defaults.removeObject(forKey: $0) }

        sleepTimer = .off
        persistentQueue = false
        pauseListenHistory = false
        pauseSearchHistory = false
        hideExplicitContent = false
        disableScreenshots = false
        showLyricsAutomatically = false
        lyricsFontSize = .medium
        showLyricsTranslation = true

        NotificationCenter.default.post(name: .settingsChanged, object: nil)
        flash(\.showResetAllCompleted)
    }

    /// Shows a confirmation flag for two seconds with a success haptic.
    private func flash(_ flag: ReferenceWritableKeyPath<SettingsViewModel, Bool>) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        self[keyPath: flag] = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            self[keyPath: flag] = false
        }
    }
}

extension Notification.Name {
    static let settingsChanged = Notification.Name("settingsChanged")
}

import Foundation

/// Persists playback state (queue, position, settings) across app launches.
/// Only saves when the "Persistent Queue" setting is enabled.
@MainActor
final class PlaybackStatePersistence {

    struct PersistedPlaybackState: Codable {
        let queue: [Song]
        let currentIndex: Int
        let currentTime: TimeInterval
        let wasPlaying: Bool
        let shuffleEnabled: Bool
        let repeatMode: String  // RepeatMode raw value
        let savedAt: Date
    }

    // v2: state saved by earlier versions holds identifiers that cannot be played any more.
    private static let storageKey = "persisted_playback_state_v2"
    private static let settingKey = "persistentQueue"

    /// Whether the user has enabled persistent queue in settings
    var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: Self.settingKey)
    }

    func save(
        queue: [Song],
        currentIndex: Int,
        currentTime: TimeInterval,
        isPlaying: Bool,
        shuffleEnabled: Bool,
        repeatMode: String
    ) {
        guard isEnabled, !queue.isEmpty else { return }

        let state = PersistedPlaybackState(
            queue: queue,
            currentIndex: currentIndex,
            currentTime: currentTime,
            wasPlaying: isPlaying,
            shuffleEnabled: shuffleEnabled,
            repeatMode: repeatMode,
            savedAt: Date()
        )
        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }

    /// Restore persisted state. Returns nil if nothing saved or expired (>7 days).
    func restore() -> PersistedPlaybackState? {
        guard isEnabled,
            let data = UserDefaults.standard.data(forKey: Self.storageKey),
            let state = try? JSONDecoder().decode(PersistedPlaybackState.self, from: data)
        else { return nil }

        guard Date().timeIntervalSince(state.savedAt) < 7 * 24 * 3600 else {
            clear()
            return nil
        }
        return state
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: Self.storageKey)
    }
}

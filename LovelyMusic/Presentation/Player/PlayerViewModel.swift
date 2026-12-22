import Foundation
import SwiftUI
import os

// MARK: - Playback Error Categories

enum PlaybackErrorCategory {
    case noInternet
    case songUnavailable
    case previewUnavailable
    case unknown

    var icon: String {
        switch self {
        case .noInternet: return "wifi.slash"
        case .songUnavailable: return "trash.circle"
        case .previewUnavailable: return "waveform.slash"
        case .unknown: return "exclamationmark.triangle"
        }
    }

    var title: String {
        switch self {
        case .noInternet: return String(localized: "No Internet Connection")
        case .songUnavailable: return String(localized: "Song No Longer Available")
        case .previewUnavailable: return String(localized: "No Preview Available")
        case .unknown: return String(localized: "Playback Error")
        }
    }

    var action: String {
        switch self {
        case .noInternet: return String(localized: "Check your connection and try again")
        case .songUnavailable: return String(localized: "This song is not available in the Apple Music catalog")
        case .previewUnavailable: return String(localized: "Subscribe to Apple Music to hear the full song")
        case .unknown: return String(localized: "Something went wrong")
        }
    }
}

@MainActor
@Observable
final class PlayerViewModel {
    // MARK: - Dependencies
    private let audioEngine: AudioEngine
    private let getLyricsUseCase: GetLyricsUseCase
    private let managePlaylistUseCase: ManagePlaylistUseCase
    private let manageFavoritesUseCase: ManageFavoritesUseCase
    private let premiumManager: PremiumManager
    private let telemetryManager: TelemetryManager

    // MARK: - Lyrics
    private(set) var lyrics: SyncedLyrics?
    private(set) var isLoadingLyrics = false

    // MARK: - Dynamic Theme
    var dominantColor: Color = Theme.Colors.brandGradientStart
    private var colorExtractionTask: Task<Void, Never>?
    private var lastColorExtractedSongId: String?

    // MARK: - Favorites tracking
    private var _favoriteRevision = 0

    // MARK: - State
    private(set) var streamError: String?
    private(set) var streamErrorCategory: PlaybackErrorCategory?
    private(set) var bufferingTooLong = false

    /// Song IDs that failed to load. Used by the UI to hide unplayable items from lists.
    private(set) var unavailableSongIds: Set<String> = []
    var isFullPlayerPresented: Bool = false
    var isQueuePresented: Bool = false
    var isLyricsVisible: Bool = false
    var showLyricsPaywall: Bool = false
    var isDockHidden: Bool = false

    var canAccessFullLyrics: Bool { premiumManager.canAccess(.syncedLyrics) }

    // MARK: - Retry
    private var retryCount = 0
    private let maxRetries = 3
    private var bufferingTimerTask: Task<Void, Never>?

    // MARK: - Observation Guards (prevent subscription stacking)
    private var isObservingErrors = false
    private var isObservingBuffering = false
    private var isObservingTrackChanges = false

    var currentSong: Song? { audioEngine.currentTrack }
    var isPlaying: Bool { audioEngine.isPlaying }
    var currentTime: TimeInterval { audioEngine.currentTime }
    var duration: TimeInterval { audioEngine.duration }
    var queue: [Song] { audioEngine.queue }
    var isBuffering: Bool { audioEngine.isBuffering }
    var playbackError: String? { audioEngine.lastError }
    /// True while the user hears 30-second previews instead of full songs.
    var isPlayingPreviews: Bool { audioEngine.isPlayingPreviews }
    var playbackSpeed: Float {
        get { audioEngine.playbackSpeed }
        set { audioEngine.playbackSpeed = newValue }
    }
    var playbackSpeedLabel: String {
        let speed = audioEngine.playbackSpeed
        if speed == Float(Int(speed)) {
            return "\(Int(speed))x"
        }
        return "\(String(format: "%.2g", speed))x"
    }
    var shuffleEnabled: Bool {
        get { audioEngine.shuffleEnabled }
        set { audioEngine.shuffleEnabled = newValue }
    }
    var repeatMode: AudioEngine.RepeatMode {
        get { audioEngine.repeatMode }
        set { audioEngine.repeatMode = newValue }
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return currentTime / duration
    }

    var hasTrack: Bool { currentSong != nil }
    var canRetry: Bool { retryCount < maxRetries && currentSong != nil }
    var currentIndex: Int { audioEngine.currentIndex }

    // MARK: - Init

    init(
        audioEngine: AudioEngine,
        getLyricsUseCase: GetLyricsUseCase,
        managePlaylistUseCase: ManagePlaylistUseCase,
        manageFavoritesUseCase: ManageFavoritesUseCase,
        premiumManager: PremiumManager,
        telemetryManager: TelemetryManager = .shared
    ) {
        self.audioEngine = audioEngine
        self.getLyricsUseCase = getLyricsUseCase
        self.managePlaylistUseCase = managePlaylistUseCase
        self.manageFavoritesUseCase = manageFavoritesUseCase
        self.premiumManager = premiumManager
        self.telemetryManager = telemetryManager
        observeAudioEngineErrors()
        observeBufferingState()
        observeTrackChanges()
    }

    // MARK: - Actions

    func play(song: Song, fromQueue: [Song] = []) {
        telemetryManager.trackEvent("song_play", parameters: ["song_id": song.id])
        resetErrorState()
        audioEngine.play(song: song, fromQueue: fromQueue)

        Task { [managePlaylistUseCase] in
            guard !UserDefaults.standard.bool(forKey: "pauseListenHistory") else { return }
            do {
                try await managePlaylistUseCase.addToHistory(song)
            } catch {
                Log.player.error(
                    "Failed to add song to history: \(error.localizedDescription, privacy: .public)"
                )
            }
        }
        Task { [weak self] in await self?.loadLyrics(for: song) }
    }

    func loadLyrics(for song: Song) async {
        isLoadingLyrics = true
        lyrics = nil
        do {
            lyrics = try await getLyricsUseCase.execute(
                title: song.title,
                artist: song.artistName,
                duration: song.duration
            )
            if lyrics != nil && UserDefaults.standard.bool(forKey: "showLyricsAutomatically") {
                isLyricsVisible = true
            }
        } catch {
            Log.player.error("Failed to load lyrics: \(error)")
        }
        isLoadingLyrics = false
    }

    func playPause() {
        audioEngine.playPause()
    }

    func next() {
        resetErrorState()
        audioEngine.next()
    }

    func previous() {
        resetErrorState()
        audioEngine.previous()
    }

    func seek(to time: TimeInterval) {
        audioEngine.seek(to: time)
    }

    func seekToProgress(_ progress: Double) {
        seek(to: progress * duration)
    }

    func toggleShuffle() {
        shuffleEnabled.toggle()
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    private static let availableSpeeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    func cyclePlaybackSpeed() {
        let speeds = Self.availableSpeeds
        if let index = speeds.firstIndex(of: playbackSpeed) {
            playbackSpeed = speeds[(index + 1) % speeds.count]
        } else {
            playbackSpeed = 1.0
        }
    }

    func addToQueue(_ song: Song) {
        audioEngine.addToQueue(song)
    }

    /// Insert a song to play immediately after the current track without
    /// interrupting playback. If the queue is empty, starts playback with this song.
    func playNext(_ song: Song) {
        if queue.isEmpty {
            play(song: song)
            return
        }
        audioEngine.insertInQueue(song, at: currentIndex + 1)
    }

    func removeFromQueue(at index: Int) {
        audioEngine.removeFromQueue(at: index)
    }

    func moveToTop(song: Song) {
        guard let songIndex = queue.firstIndex(where: { $0.id == song.id }),
            songIndex > currentIndex + 1
        else { return }
        audioEngine.moveInQueue(from: IndexSet(integer: songIndex), to: currentIndex + 1)
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        audioEngine.moveInQueue(from: source, to: destination)
    }

    func playFromQueue(at index: Int) {
        guard index < queue.count else { return }
        resetErrorState()
        let song = queue[index]
        audioEngine.play(song: song, fromQueue: queue)
        Task { [weak self] in await self?.loadLyrics(for: song) }
    }

    // MARK: - Favorites

    func isFavorite(songId: String) -> Bool {
        _ = _favoriteRevision
        return manageFavoritesUseCase.isFavorite(songId: songId)
    }

    var isCurrentSongFavorite: Bool {
        _ = _favoriteRevision
        guard let songId = currentSong?.id else { return false }
        return manageFavoritesUseCase.isFavorite(songId: songId)
    }

    func toggleFavorite(song: Song) async {
        do {
            try await manageFavoritesUseCase.toggleFavorite(song: song)
            _favoriteRevision += 1
        } catch {
            Log.player.error(
                "Failed to toggle favorite: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Playback Restoration

    /// Restore playback from persisted state on app launch
    func restorePersistedPlayback() {
        guard let state = audioEngine.playbackStatePersistence?.restore() else { return }
        audioEngine.restorePlaybackState(state)
    }

    // MARK: - Error Handling

    func retryCurrentSong() {
        guard retryCount < maxRetries, let song = currentSong else { return }
        retryCount += 1
        streamError = nil
        streamErrorCategory = nil
        audioEngine.play(song: song, fromQueue: queue)
    }

    func dismissError() {
        streamError = nil
        streamErrorCategory = nil
    }

    private func resetErrorState() {
        retryCount = 0
        streamError = nil
        streamErrorCategory = nil
        bufferingTooLong = false
    }

    // MARK: - Observation

    private func observeAudioEngineErrors() {
        guard !isObservingErrors else { return }
        isObservingErrors = true
        withObservationTracking {
            _ = self.audioEngine.lastError
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isObservingErrors = false
                self.handleErrorChange()
                self.observeAudioEngineErrors()
            }
        }
    }

    private func handleErrorChange() {
        guard let error = audioEngine.lastError else {
            streamError = nil
            streamErrorCategory = nil
            return
        }
        let songId = audioEngine.lastFailedSongId ?? currentSong?.id ?? ""
        telemetryManager.recordError(
            NSError(domain: "LovelyMusic.Playback", code: -1, userInfo: [NSLocalizedDescriptionKey: error]),
            additionalInfo: ["song_id": songId]
        )
        let category = categorizeError(from: error)
        streamError = error
        streamErrorCategory = category
        if category == .songUnavailable, let id = audioEngine.lastFailedSongId {
            unavailableSongIds.insert(id)
        }
    }

    private func observeBufferingState() {
        guard !isObservingBuffering else { return }
        isObservingBuffering = true
        withObservationTracking {
            _ = self.audioEngine.isBuffering
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isObservingBuffering = false
                self.handleBufferingChange()
                self.observeBufferingState()
            }
        }
    }

    private func handleBufferingChange() {
        bufferingTimerTask?.cancel()
        if audioEngine.isBuffering {
            bufferingTimerTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(15))
                guard let self, !Task.isCancelled else { return }
                self.bufferingTooLong = true
            }
        } else {
            bufferingTooLong = false
        }
    }

    private func observeTrackChanges() {
        guard !isObservingTrackChanges else { return }
        isObservingTrackChanges = true
        withObservationTracking {
            _ = self.audioEngine.currentTrack
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isObservingTrackChanges = false
                self.extractDominantColor()
                self.audioEngine.savePlaybackState()
                if let song = self.currentSong, song.id != self.lastLyricsSongId {
                    self.lastLyricsSongId = song.id
                    Task { [weak self] in await self?.loadLyrics(for: song) }
                }
                self.observeTrackChanges()
            }
        }
    }

    private var lastLyricsSongId: String?

    private func extractDominantColor() {
        let songId = currentSong?.id
        guard songId != lastColorExtractedSongId else { return }
        lastColorExtractedSongId = songId

        colorExtractionTask?.cancel()

        guard let urlString = currentSong?.thumbnailURL,
            let url = URL(string: urlString)
        else {
            withAnimation(.easeOut(duration: 0.3)) {
                dominantColor = Theme.Colors.brandGradientStart
            }
            return
        }

        colorExtractionTask = Task { [weak self] in
            let color = await DominantColorExtractor.extractColor(from: url)
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                self.dominantColor = color ?? Theme.Colors.brandGradientStart
            }
        }
    }

    private func categorizeError(from error: String) -> PlaybackErrorCategory {
        let lower = error.lowercased()
        if lower.contains("preview") {
            return .previewUnavailable
        } else if lower.contains("network") || lower.contains("internet") || lower.contains("offline") {
            return .noInternet
        } else if lower.contains("no longer available") || lower.contains("not found") {
            return .songUnavailable
        } else {
            return .unknown
        }
    }
}

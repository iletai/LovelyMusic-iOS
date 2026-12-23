import AVFoundation
import MusicKit

struct BackendSnapshot: Equatable {
    var isPlaying = false
    var isBuffering = false
    var time: TimeInterval = 0
    var currentSongID: String?
    /// Known item duration; `nil` means "use the catalog duration".
    var duration: TimeInterval?
    var failure: String?
}

enum PlaybackError: LocalizedError {
    case unavailable
    case noPreview

    var errorDescription: String? {
        switch self {
        case .unavailable: return String(localized: "This song is no longer available.")
        case .noPreview: return String(localized: "A preview isn't available for this song.")
        }
    }
}

/// One way of making sound: full Apple Music playback or 30-second previews.
/// The engine owns the queue; a backend only plays the songs it is given.
@MainActor
protocol PlaybackBackend: AnyObject {
    var snapshot: BackendSnapshot { get }
    func load(_ songs: [Song], startAt index: Int, time: TimeInterval) async throws
    func resume() async throws
    func pause()
    func stop()
    func seek(to time: TimeInterval)
    func skipToNext() async
    func skipToPrevious() async
    func append(_ songs: [Song], playNext: Bool) async throws
    func setShuffle(_ enabled: Bool)
    func setRepeat(_ mode: AudioEngine.RepeatMode)
    func setRate(_ rate: Float)
}

// MARK: - Apple Music (subscribers)

/// Full-length playback through `ApplicationMusicPlayer`, which also owns Now Playing and remote commands.
@MainActor
final class AppleMusicBackend: PlaybackBackend {
    private let player = ApplicationMusicPlayer.shared
    private let resolver: MusicItemResolving
    private var pendingTime: TimeInterval = 0

    init(resolver: MusicItemResolving) {
        self.resolver = resolver
    }

    var snapshot: BackendSnapshot {
        var currentID: String?
        if case .song(let song)? = player.queue.currentEntry?.item { currentID = song.id.rawValue }
        return BackendSnapshot(
            isPlaying: player.state.playbackStatus == .playing,
            time: player.playbackTime,
            currentSongID: currentID
        )
    }

    func load(_ songs: [Song], startAt index: Int, time: TimeInterval) async throws {
        let items = try await resolver.musicKitSongs(ids: songs.map(\.id))
        guard let start = items.first(where: { $0.id.rawValue == songs[index].id }) else {
            throw PlaybackError.unavailable
        }
        player.queue = ApplicationMusicPlayer.Queue(for: items, startingAt: start)
        pendingTime = time
    }

    func resume() async throws {
        try await player.play()
        if pendingTime > 0 {
            player.playbackTime = pendingTime
            pendingTime = 0
        }
    }

    func pause() { player.pause() }
    func stop() { player.stop() }
    func seek(to time: TimeInterval) { player.playbackTime = time }
    func skipToNext() async { try? await player.skipToNextEntry() }
    func skipToPrevious() async { try? await player.skipToPreviousEntry() }

    func append(_ songs: [Song], playNext: Bool) async throws {
        let items = try await resolver.musicKitSongs(ids: songs.map(\.id))
        try await player.queue.insert(items, position: playNext ? .afterCurrentEntry : .tail)
    }

    func setShuffle(_ enabled: Bool) { player.state.shuffleMode = enabled ? .songs : .off }

    func setRepeat(_ mode: AudioEngine.RepeatMode) {
        switch mode {
        case .off: player.state.repeatMode = MusicPlayer.RepeatMode.none
        case .all: player.state.repeatMode = .all
        case .one: player.state.repeatMode = .one
        }
    }

    func setRate(_ rate: Float) { player.state.playbackRate = rate }
}

// MARK: - Previews (no subscription)

/// 30-second preview clips from the catalog, played with `AVPlayer`.
/// This is the only path that needs the `audio` background mode.
@MainActor
final class PreviewBackend: PlaybackBackend {
    private let player = AVPlayer()
    private var songs: [Song] = []
    private var index = 0
    private var shuffle = false
    private var repeatMode: AudioEngine.RepeatMode = .off
    private var rate: Float = 1
    private var pendingTime: TimeInterval = 0
    private var endObserver: NSObjectProtocol?

    var snapshot: BackendSnapshot {
        let seconds = player.currentTime().seconds
        let itemDuration = player.currentItem?.duration.seconds
        return BackendSnapshot(
            isPlaying: player.timeControlStatus == .playing,
            isBuffering: player.timeControlStatus == .waitingToPlayAtSpecifiedRate,
            time: seconds.isFinite ? seconds : 0,
            currentSongID: songs.indices.contains(index) ? songs[index].id : nil,
            duration: itemDuration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil },
            failure: player.currentItem?.error?.localizedDescription
        )
    }

    func load(_ songs: [Song], startAt index: Int, time: TimeInterval) async throws {
        let playable = songs.filter { $0.previewURL != nil }
        guard let start = playable.firstIndex(where: { $0.id == songs[index].id }) else {
            throw PlaybackError.noPreview
        }
        self.songs = playable
        self.index = start
        pendingTime = time
        prepareCurrentItem()
    }

    func resume() async throws {
        AudioSessionManager.activate()
        if pendingTime > 0 {
            await player.seek(to: CMTime(seconds: pendingTime, preferredTimescale: 600))
            pendingTime = 0
        }
        player.defaultRate = rate
        player.play()
    }

    func pause() { player.pause() }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        songs = []
    }

    func seek(to time: TimeInterval) {
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600))
    }

    func skipToNext() async { advance(autoRepeat: false) }

    func skipToPrevious() async {
        guard index > 0 else { return seek(to: 0) }
        index -= 1
        prepareCurrentItem()
        player.play()
    }

    func append(_ newSongs: [Song], playNext: Bool) async throws {
        let playable = newSongs.filter { $0.previewURL != nil }
        songs.insert(contentsOf: playable, at: playNext ? min(index + 1, songs.count) : songs.count)
    }

    func setShuffle(_ enabled: Bool) { shuffle = enabled }
    func setRepeat(_ mode: AudioEngine.RepeatMode) { repeatMode = mode }

    func setRate(_ rate: Float) {
        self.rate = rate
        player.defaultRate = rate
        if player.timeControlStatus != .paused { player.rate = rate }
    }

    private func prepareCurrentItem() {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        guard let url = songs[index].previewURL.flatMap(URL.init(string:)) else { return }
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.advance(autoRepeat: true) }
        }
    }

    private func advance(autoRepeat: Bool) {
        if autoRepeat, repeatMode == .one {
            seek(to: 0)
            player.play()
            return
        }
        let next: Int?
        if shuffle, songs.count > 1 {
            next = (0..<songs.count).filter { $0 != index }.randomElement()
        } else if index + 1 < songs.count {
            next = index + 1
        } else {
            next = repeatMode == .all ? 0 : nil
        }
        guard let next else {
            player.pause()
            return
        }
        index = next
        prepareCurrentItem()
        player.play()
    }
}

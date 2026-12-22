import Foundation
import MediaPlayer
import Observation

/// Owns the play queue and mirrors the state of the active `PlaybackBackend`
/// (Apple Music for subscribers, previews otherwise) for the UI.
@MainActor
@Observable
final class AudioEngine {
    enum RepeatMode: String, Codable {
        case off, all, one
    }

    // MARK: - State
    private(set) var currentTrack: Song?
    private(set) var queue: [Song] = []
    private(set) var currentIndex: Int = 0
    private(set) var isPlaying = false
    private(set) var isBuffering = false
    private(set) var duration: TimeInterval = 0
    private(set) var currentTime: TimeInterval = 0
    private(set) var lastError: String?
    private(set) var lastFailedSongId: String?
    /// True while the user is hearing 30-second previews instead of full tracks.
    private(set) var isPlayingPreviews = false

    var shuffleEnabled = false {
        didSet {
            guard shuffleEnabled != oldValue else { return }
            UserDefaults.standard.set(shuffleEnabled, forKey: "shuffleEnabled")
            appleMusic.setShuffle(shuffleEnabled)
            preview.setShuffle(shuffleEnabled)
        }
    }

    var repeatMode: RepeatMode = .off {
        didSet {
            guard repeatMode != oldValue else { return }
            UserDefaults.standard.set(repeatMode.rawValue, forKey: "repeatMode")
            appleMusic.setRepeat(repeatMode)
            preview.setRepeat(repeatMode)
        }
    }

    var playbackSpeed: Float = 1.0 {
        didSet {
            guard playbackSpeed != oldValue else { return }
            UserDefaults.standard.set(playbackSpeed, forKey: "playbackSpeed")
            activeBackend?.setRate(playbackSpeed)
        }
    }

    @ObservationIgnored var playbackStatePersistence: PlaybackStatePersistence?

    // MARK: - Private
    @ObservationIgnored private let appleMusic: PlaybackBackend
    @ObservationIgnored private let preview: PlaybackBackend
    @ObservationIgnored private let canPlayCatalog: () -> Bool
    @ObservationIgnored private var activeBackend: PlaybackBackend?
    @ObservationIgnored private var backendLoaded = false
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private let nowPlayingManager = NowPlayingManager()
    @ObservationIgnored private let remoteCommandManager = RemoteCommandManager()

    init(
        appleMusic: PlaybackBackend,
        preview: PlaybackBackend,
        canPlayCatalog: @escaping () -> Bool
    ) {
        self.appleMusic = appleMusic
        self.preview = preview
        self.canPlayCatalog = canPlayCatalog
        let defaults = UserDefaults.standard
        let savedSpeed = defaults.float(forKey: "playbackSpeed")
        playbackSpeed = savedSpeed > 0 ? savedSpeed : 1.0
        shuffleEnabled = defaults.bool(forKey: "shuffleEnabled")
        repeatMode = RepeatMode(rawValue: defaults.string(forKey: "repeatMode") ?? "") ?? .off
        configureRemoteCommands()
        AudioSessionManager.onResume = { [weak self] in
            guard let self, self.isPlayingPreviews, !self.isPlaying else { return }
            self.playPause()
        }
    }

    // MARK: - Transport

    func play(song: Song, fromQueue: [Song] = []) {
        var list = (fromQueue.isEmpty ? [song] : fromQueue).filter { !$0.isLegacyIdentifier }
        if !list.contains(where: { $0.id == song.id }) { list.insert(song, at: 0) }
        queue = list
        currentIndex = list.firstIndex { $0.id == song.id } ?? 0
        startPlayback(time: 0, autoplay: true)
    }

    func playPause() {
        guard currentTrack != nil else { return }
        guard backendLoaded, let backend = activeBackend else {
            startPlayback(time: currentTime, autoplay: true)
            return
        }
        if isPlaying {
            backend.pause()
        } else {
            Task { [weak self] in
                do { try await backend.resume() } catch { self?.fail(error) }
                self?.refresh()
            }
        }
        isPlaying.toggle()
        publishPlaybackState()
    }

    func next() {
        guard backendLoaded, let backend = activeBackend else {
            guard currentIndex + 1 < queue.count else { return }
            currentIndex += 1
            startPlayback(time: 0, autoplay: true)
            return
        }
        Task { [weak self] in
            await backend.skipToNext()
            self?.refresh()
        }
    }

    func previous() {
        guard backendLoaded, let backend = activeBackend else {
            guard currentIndex > 0 else { return }
            currentIndex -= 1
            startPlayback(time: 0, autoplay: true)
            return
        }
        if currentTime > 3 || currentIndex == 0 {
            seek(to: 0)
            return
        }
        Task { [weak self] in
            await backend.skipToPrevious()
            self?.refresh()
        }
    }

    func seek(to time: TimeInterval) {
        let target = max(0, duration > 0 ? min(time, duration) : time)
        currentTime = target
        activeBackend?.seek(to: target)
        publishPlaybackState()
    }

    func stop() {
        loadTask?.cancel()
        pollTask?.cancel()
        activeBackend?.stop()
        activeBackend = nil
        backendLoaded = false
        currentTrack = nil
        queue = []
        currentIndex = 0
        isPlaying = false
        isBuffering = false
        currentTime = 0
        duration = 0
        nowPlayingManager.updateNowPlayingInfo(song: nil, duration: 0)
    }

    // MARK: - Queue

    func addToQueue(_ song: Song) {
        guard !song.isLegacyIdentifier else { return }
        queue.append(song)
        if backendLoaded, let backend = activeBackend {
            Task { try? await backend.append([song], playNext: false) }
        }
    }

    /// Inserts `song` at `index`. A song already in the queue is moved, not duplicated.
    func insertInQueue(_ song: Song, at index: Int) {
        guard !song.isLegacyIdentifier, song.id != currentTrack?.id else { return }
        let existing = queue.firstIndex { $0.id == song.id }
        var target = index
        if let existing {
            queue.remove(at: existing)
            if existing < index { target -= 1 }
        }
        target = max(0, min(target, queue.count))
        queue.insert(song, at: target)
        if let id = currentTrack?.id, let moved = queue.firstIndex(where: { $0.id == id }) { currentIndex = moved }
        guard backendLoaded, let backend = activeBackend else { return }
        if existing == nil, target == currentIndex + 1 {
            Task { try? await backend.append([song], playNext: true) }
        } else {
            reloadKeepingPosition()
        }
    }

    func removeFromQueue(at index: Int) {
        guard queue.indices.contains(index), index != currentIndex else { return }
        queue.remove(at: index)
        if index < currentIndex { currentIndex -= 1 }
        if backendLoaded { reloadKeepingPosition() }
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        let currentId = currentTrack?.id
        queue.move(fromOffsets: source, toOffset: destination)
        if let currentId, let moved = queue.firstIndex(where: { $0.id == currentId }) { currentIndex = moved }
        if backendLoaded { reloadKeepingPosition() }
    }

    // MARK: - Persistence

    func savePlaybackState() {
        playbackStatePersistence?.save(
            queue: queue, currentIndex: currentIndex, currentTime: currentTime,
            isPlaying: isPlaying, shuffleEnabled: shuffleEnabled, repeatMode: repeatMode.rawValue
        )
    }

    /// Restores the queue and position without starting playback.
    func restorePlaybackState(_ state: PlaybackStatePersistence.PersistedPlaybackState) {
        let songs = state.queue.filter { !$0.isLegacyIdentifier }
        guard songs.indices.contains(state.currentIndex), songs.count == state.queue.count else { return }
        queue = songs
        currentIndex = state.currentIndex
        currentTrack = songs[state.currentIndex]
        currentTime = state.currentTime
        duration = Double(currentTrack?.duration ?? 0)
        shuffleEnabled = state.shuffleEnabled
        repeatMode = RepeatMode(rawValue: state.repeatMode) ?? .off
    }

    // MARK: - Loading

    private func startPlayback(time: TimeInterval, autoplay: Bool) {
        guard queue.indices.contains(currentIndex) else { return }
        let song = queue[currentIndex]
        currentTrack = song
        currentTime = time
        duration = Double(song.duration ?? 0)
        lastError = nil
        lastFailedSongId = nil
        isBuffering = autoplay
        isLoading = true
        backendLoaded = false

        let backend = selectBackend()
        let lower = max(0, currentIndex - 20)
        let window = Array(queue[lower..<min(queue.count, currentIndex + 80)])
        let start = currentIndex - lower
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            do {
                try await backend.load(window, startAt: start, time: time)
                backend.setShuffle(self?.shuffleEnabled ?? false)
                backend.setRepeat(self?.repeatMode ?? .off)
                if autoplay { try await backend.resume() }
                guard !Task.isCancelled, let self else { return }
                backend.setRate(self.playbackSpeed)
                self.backendLoaded = true
                self.isLoading = false
                self.refresh()
            } catch is CancellationError {
                return
            } catch {
                self?.fail(error)
            }
        }
        startPolling()
    }

    private func reloadKeepingPosition() {
        startPlayback(time: currentTime, autoplay: isPlaying)
    }

    private func selectBackend() -> PlaybackBackend {
        let backend = canPlayCatalog() ? appleMusic : preview
        if activeBackend !== backend {
            activeBackend?.stop()
            activeBackend = backend
            isPlayingPreviews = backend === preview
            if isPlayingPreviews {
                remoteCommandManager.setup()
            } else {
                // ApplicationMusicPlayer owns Now Playing and remote commands.
                remoteCommandManager.tearDown()
                nowPlayingManager.updateNowPlayingInfo(song: nil, duration: 0)
            }
        }
        return backend
    }

    private func fail(_ error: Error) {
        guard !Task.isCancelled else { return }
        lastFailedSongId = currentTrack?.id
        lastError = error.localizedDescription
        isLoading = false
        isBuffering = false
        isPlaying = false
    }

    // MARK: - State mirroring

    private func startPolling() {
        guard pollTask == nil || pollTask?.isCancelled == true else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.refresh()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    /// Copies the backend state into the observable properties (backends are not observable).
    func refresh() {
        guard !isLoading, backendLoaded, let backend = activeBackend else { return }
        let snapshot = backend.snapshot
        if let failure = snapshot.failure, lastError == nil {
            lastFailedSongId = currentTrack?.id
            lastError = failure
        }
        if isPlaying != snapshot.isPlaying { isPlaying = snapshot.isPlaying }
        if isBuffering != snapshot.isBuffering { isBuffering = snapshot.isBuffering }
        if abs(currentTime - snapshot.time) > 0.01 { currentTime = snapshot.time }

        if let id = snapshot.currentSongID, id != currentTrack?.id, let index = index(of: id) {
            currentIndex = index
            currentTrack = queue[index]
            lastError = nil
            duration = snapshot.duration ?? Double(queue[index].duration ?? 0)
            publishTrackChange()
        } else if let itemDuration = snapshot.duration, abs(itemDuration - duration) > 0.5 {
            duration = itemDuration
            publishTrackChange()
        }
    }

    private func index(of id: String) -> Int? {
        let start = min(currentIndex, queue.count)
        return queue[start...].firstIndex { $0.id == id } ?? queue.firstIndex { $0.id == id }
    }

    // MARK: - Now Playing (previews only)

    private func publishTrackChange() {
        guard isPlayingPreviews else { return }
        nowPlayingManager.updateNowPlayingInfo(song: currentTrack, duration: duration)
        publishPlaybackState()
    }

    private func publishPlaybackState() {
        guard isPlayingPreviews else { return }
        nowPlayingManager.updatePlaybackState(
            isPlaying: isPlaying, currentTime: currentTime, rate: isPlaying ? Double(playbackSpeed) : 0)
    }

    private func configureRemoteCommands() {
        remoteCommandManager.onPlay = { [weak self] in
            guard let self, !self.isPlaying else { return }
            self.playPause()
        }
        remoteCommandManager.onPause = { [weak self] in
            guard let self, self.isPlaying else { return }
            self.playPause()
        }
        remoteCommandManager.onNext = { [weak self] in self?.next() }
        remoteCommandManager.onPrevious = { [weak self] in self?.previous() }
        remoteCommandManager.onSeek = { [weak self] in self?.seek(to: $0) }
        remoteCommandManager.currentTime = { [weak self] in self?.currentTime ?? 0 }
        remoteCommandManager.duration = { [weak self] in self?.duration ?? 0 }
    }
}

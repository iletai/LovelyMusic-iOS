import XCTest
@testable import LovelyMusic

/// Records what the engine asks of a backend and lets tests drive its reported state.
@MainActor
final class MockPlaybackBackend: PlaybackBackend {
    var snapshot = BackendSnapshot()
    private(set) var loadedSongs: [Song] = []
    private(set) var loadedStart = 0
    private(set) var resumeCount = 0
    private(set) var pauseCount = 0
    private(set) var stopCount = 0
    private(set) var nextCount = 0
    private(set) var appended: [(songs: [Song], playNext: Bool)] = []
    private(set) var shuffle = false
    private(set) var repeatMode: AudioEngine.RepeatMode = .off
    var loadError: Error?

    func load(_ songs: [Song], startAt index: Int, time: TimeInterval) async throws {
        if let loadError { throw loadError }
        loadedSongs = songs
        loadedStart = index
        snapshot.currentSongID = songs[index].id
    }

    func resume() async throws {
        resumeCount += 1
        snapshot.isPlaying = true
    }

    func pause() {
        pauseCount += 1
        snapshot.isPlaying = false
    }

    func stop() { stopCount += 1 }
    func seek(to time: TimeInterval) { snapshot.time = time }
    func skipToNext() async { nextCount += 1 }
    func skipToPrevious() async {}
    func append(_ songs: [Song], playNext: Bool) async throws { appended.append((songs, playNext)) }
    func setShuffle(_ enabled: Bool) { shuffle = enabled }
    func setRepeat(_ mode: AudioEngine.RepeatMode) { repeatMode = mode }
    func setRate(_ rate: Float) {}
}

@MainActor
final class AudioEngineTests: XCTestCase {
    private var appleMusic: MockPlaybackBackend!
    private var preview: MockPlaybackBackend!
    private var canPlayCatalog = true

    override func setUp() async throws {
        appleMusic = MockPlaybackBackend()
        preview = MockPlaybackBackend()
        canPlayCatalog = true
    }

    private func makeEngine() -> AudioEngine {
        AudioEngine(appleMusic: appleMusic, preview: preview, canPlayCatalog: { [unowned self] in canPlayCatalog })
    }

    private func song(_ id: String) -> Song {
        Song(id: id, title: "Song \(id)", artistName: "Artist", artistId: nil, albumName: nil, albumId: nil,
             duration: 200, thumbnailURL: nil, previewURL: "https://example.com/\(id).m4a")
    }

    private func settle(_ engine: AudioEngine, until condition: () -> Bool) async {
        for _ in 0..<80 where !condition() {
            try? await Task.sleep(for: .milliseconds(25))
        }
    }

    func testSubscriberPlaysThroughAppleMusicBackend() async {
        let engine = makeEngine()
        engine.play(song: song("2"), fromQueue: [song("1"), song("2"), song("3")])
        await settle(engine) { engine.isPlaying }

        XCTAssertFalse(engine.isPlayingPreviews)
        XCTAssertEqual(engine.currentTrack?.id, "2")
        XCTAssertEqual(appleMusic.loadedSongs.map(\.id), ["1", "2", "3"])
        XCTAssertEqual(appleMusic.loadedStart, 1)
        XCTAssertEqual(appleMusic.resumeCount, 1)
        XCTAssertEqual(preview.resumeCount, 0)
    }

    func testNonSubscriberFallsBackToPreviews() async {
        canPlayCatalog = false
        let engine = makeEngine()
        engine.play(song: song("1"))
        await settle(engine) { engine.isPlaying }

        XCTAssertTrue(engine.isPlayingPreviews)
        XCTAssertEqual(preview.resumeCount, 1)
        XCTAssertEqual(appleMusic.resumeCount, 0)
    }

    func testSwitchingBackendStopsThePreviousOne() async {
        canPlayCatalog = false
        let engine = makeEngine()
        engine.play(song: song("1"))
        await settle(engine) { engine.isPlaying }

        canPlayCatalog = true
        engine.play(song: song("2"))
        await settle(engine) { self.appleMusic.resumeCount == 1 }

        XCTAssertEqual(preview.stopCount, 1)
        XCTAssertFalse(engine.isPlayingPreviews)
    }

    func testLegacyIdentifiersAreNeverQueued() async {
        let engine = makeEngine()
        let legacy = Song(id: "dQw4w9WgXcQ", title: "Old", artistName: "A", artistId: nil, albumName: nil, albumId: nil, duration: 10, thumbnailURL: nil)
        engine.play(song: song("1"), fromQueue: [legacy, song("1")])
        await settle(engine) { engine.isPlaying }

        XCTAssertEqual(engine.queue.map(\.id), ["1"])
        engine.addToQueue(legacy)
        XCTAssertEqual(engine.queue.count, 1)
    }

    func testPlayPauseTogglesBackend() async {
        let engine = makeEngine()
        engine.play(song: song("1"))
        await settle(engine) { engine.isPlaying }

        engine.playPause()
        XCTAssertEqual(appleMusic.pauseCount, 1)
        XCTAssertFalse(engine.isPlaying)
    }

    func testIndexFollowsBackendTrackChange() async {
        let engine = makeEngine()
        engine.play(song: song("1"), fromQueue: [song("1"), song("2")])
        await settle(engine) { engine.isPlaying }

        appleMusic.snapshot.currentSongID = "2"
        engine.refresh()

        XCTAssertEqual(engine.currentTrack?.id, "2")
        XCTAssertEqual(engine.currentIndex, 1)
    }

    func testAddToQueueAppendsToBackend() async {
        let engine = makeEngine()
        engine.play(song: song("1"))
        await settle(engine) { engine.isPlaying }

        engine.addToQueue(song("9"))
        await settle(engine) { !self.appleMusic.appended.isEmpty }

        XCTAssertEqual(engine.queue.map(\.id), ["1", "9"])
        XCTAssertEqual(appleMusic.appended.first?.playNext, false)
    }

    func testInsertNextUsesPlayNextPosition() async {
        let engine = makeEngine()
        engine.play(song: song("1"), fromQueue: [song("1"), song("2")])
        await settle(engine) { engine.isPlaying }

        engine.insertInQueue(song("7"), at: 1)
        await settle(engine) { !self.appleMusic.appended.isEmpty }

        XCTAssertEqual(engine.queue.map(\.id), ["1", "7", "2"])
        XCTAssertEqual(appleMusic.appended.first?.playNext, true)
    }

    func testLoadFailureSurfacesError() async {
        appleMusic.loadError = PlaybackError.unavailable
        let engine = makeEngine()
        engine.play(song: song("1"))
        await settle(engine) { engine.lastError != nil }

        XCTAssertNotNil(engine.lastError)
        XCTAssertEqual(engine.lastFailedSongId, "1")
        XCTAssertFalse(engine.isPlaying)
    }

    func testShuffleAndRepeatAreForwardedToBackends() {
        let engine = makeEngine()
        engine.shuffleEnabled = true
        engine.repeatMode = .one
        XCTAssertTrue(appleMusic.shuffle)
        XCTAssertEqual(preview.repeatMode, .one)
        engine.shuffleEnabled = false
        engine.repeatMode = .off
    }

    func testSeekClampsToDuration() async {
        let engine = makeEngine()
        engine.play(song: song("1"))
        await settle(engine) { engine.isPlaying }

        engine.seek(to: 9_999)
        XCTAssertEqual(engine.currentTime, engine.duration)
    }
}

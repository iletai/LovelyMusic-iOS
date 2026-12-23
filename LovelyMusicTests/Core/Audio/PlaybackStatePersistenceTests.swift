import XCTest
@testable import LovelyMusic

@MainActor
final class PlaybackStatePersistenceTests: XCTestCase {
    override func setUp() {
        UserDefaults.standard.set(true, forKey: "persistentQueue")
        PlaybackStatePersistence().clear()
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "persistentQueue")
        PlaybackStatePersistence().clear()
    }

    func testSaveAndRestoreRoundTrip() {
        let persistence = PlaybackStatePersistence()
        let song = Song(id: "1", title: "T", artistName: "A", artistId: nil, albumName: nil, albumId: nil, duration: 100, thumbnailURL: nil)
        persistence.save(queue: [song], currentIndex: 0, currentTime: 42, isPlaying: true, shuffleEnabled: false, repeatMode: "all")

        let restored = persistence.restore()
        XCTAssertEqual(restored?.queue.map(\.id), ["1"])
        XCTAssertEqual(restored?.currentTime, 42)
        XCTAssertEqual(restored?.repeatMode, "all")
    }

    func testDisabledSettingSkipsSaving() {
        UserDefaults.standard.set(false, forKey: "persistentQueue")
        let persistence = PlaybackStatePersistence()
        let song = Song(id: "1", title: "T", artistName: "A", artistId: nil, albumName: nil, albumId: nil, duration: 100, thumbnailURL: nil)
        persistence.save(queue: [song], currentIndex: 0, currentTime: 1, isPlaying: false, shuffleEnabled: false, repeatMode: "off")
        UserDefaults.standard.set(true, forKey: "persistentQueue")
        XCTAssertNil(persistence.restore())
    }
}

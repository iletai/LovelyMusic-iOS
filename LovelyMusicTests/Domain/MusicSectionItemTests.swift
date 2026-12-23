import XCTest

@testable import LovelyMusic

final class MusicSectionItemTests: XCTestCase {
    private func song(_ id: String) -> Song {
        Song(id: id, title: "S", artistName: "A", artistId: nil, albumName: nil, albumId: nil, duration: nil, thumbnailURL: nil)
    }

    private func album(_ id: String) -> Album {
        Album(id: id, title: "Al", artistName: "A", artistId: nil, year: nil, thumbnailURL: nil, songs: [])
    }

    func testItemIdsHaveKindPrefix() {
        XCTAssertEqual(MusicSectionItem.song(song("1")).id, "song-1")
        XCTAssertEqual(MusicSectionItem.album(album("2")).id, "album-2")
        XCTAssertEqual(MusicSectionItem.playlist(Playlist(id: "3", title: "P")).id, "playlist-3")
        XCTAssertEqual(
            MusicSectionItem.artist(Artist(id: "4", name: "N", thumbnailURL: nil, songs: [], albums: [], singles: [])).id,
            "artist-4")
    }

    func testIsSongSectionTrueWhenMajorityAreSongs() {
        let section = MusicSection(title: "T", items: [.song(song("1")), .song(song("2")), .album(album("3"))])
        XCTAssertTrue(section.isSongSection)
    }

    func testIsSongSectionFalseForAlbums() {
        let section = MusicSection(title: "T", items: [.album(album("1")), .album(album("2")), .song(song("3"))])
        XCTAssertFalse(section.isSongSection)
    }

    func testIsSongSectionFalseForEmptyAndSingleSong() {
        XCTAssertFalse(MusicSection(title: "T", items: []).isSongSection)
        XCTAssertFalse(MusicSection(title: "T", items: [.song(song("1"))]).isSongSection)
    }

    func testItemsAreHashable() {
        let set: Set<MusicSectionItem> = [.song(song("1")), .song(song("1")), .album(album("2"))]
        XCTAssertEqual(set.count, 2)
    }
}

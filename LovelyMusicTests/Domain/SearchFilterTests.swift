import XCTest
@testable import LovelyMusic

final class SearchFilterTests: XCTestCase {
    func testDisplayNames() {
        XCTAssertEqual(SearchFilter.songs.displayName, "Songs")
        XCTAssertEqual(SearchFilter.albums.displayName, "Albums")
        XCTAssertEqual(SearchFilter.artists.displayName, "Artists")
        XCTAssertEqual(SearchFilter.playlists.displayName, "Playlists")
    }

    func testAllCases() {
        XCTAssertEqual(SearchFilter.allCases.count, 4)
    }
}

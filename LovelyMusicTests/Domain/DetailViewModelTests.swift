import XCTest
@testable import LovelyMusic

@MainActor
final class DetailViewModelTests: XCTestCase {
    private func makeSong(_ id: String) -> Song {
        Song(id: id, title: "Song \(id)", artistName: "Artist", artistId: nil, albumName: nil, albumId: nil, duration: 200, thumbnailURL: nil)
    }

    private func wait(until condition: () -> Bool) async {
        for _ in 0..<80 where !condition() {
            try? await Task.sleep(for: .milliseconds(25))
        }
    }

    func testAlbumViewModelLoadsAlbum() async {
        let mock = MockMusicCatalogRepository()
        mock.albumResult = Album(
            id: "1", title: "Album", artistName: "Artist", artistId: nil, year: "2024", thumbnailURL: nil,
            songs: [makeSong("10"), makeSong("11")])
        let vm = AlbumViewModel(getAlbumUseCase: GetAlbumUseCase(repository: mock))
        vm.loadAlbum(browseId: "1")
        await wait { vm.album != nil }
        XCTAssertEqual(vm.album?.songs.count, 2)
        XCTAssertNil(vm.error)
    }

    func testAlbumViewModelReportsError() async {
        let mock = MockMusicCatalogRepository()
        mock.shouldThrow = true
        let vm = AlbumViewModel(getAlbumUseCase: GetAlbumUseCase(repository: mock))
        vm.loadAlbum(browseId: "1")
        await wait { vm.error != nil }
        XCTAssertNil(vm.album)
        XCTAssertNotNil(vm.error)
    }

    func testArtistViewModelLoadsArtist() async {
        let mock = MockMusicCatalogRepository()
        mock.artistResult = Artist(
            id: "5", name: "Band", thumbnailURL: nil, songs: [makeSong("20")], albums: [], singles: [])
        let vm = ArtistViewModel(getArtistUseCase: GetArtistUseCase(repository: mock))
        vm.loadArtist(browseId: "5")
        await wait { vm.artist != nil }
        XCTAssertEqual(vm.artist?.name, "Band")
        XCTAssertEqual(vm.artist?.songs.count, 1)
    }

    func testPlaylistUseCaseReturnsPlaylist() async throws {
        let mock = MockMusicCatalogRepository()
        mock.playlistResult = Playlist(id: "p1", title: "Mix", songs: [makeSong("30")], isLocal: false)
        let playlist = try await GetPlaylistUseCase(repository: mock).execute(id: "p1")
        XCTAssertEqual(playlist.songs.count, 1)
        XCTAssertFalse(playlist.isLocal)
    }
}

import Foundation
@testable import LovelyMusic

final class MockMusicCatalogRepository: MusicCatalogRepositoryProtocol {
    var searchResult: SearchResult = .empty
    var suggestions: [String] = []
    var homeResult = HomeResult(sections: [])
    var artistResult: Artist?
    var albumResult: Album?
    var playlistResult: Playlist?
    var shouldThrow = false
    var searchCallCount = 0
    var homeCallCount = 0
    var lastSearchFilter: SearchFilter?

    func search(query: String, filter: SearchFilter?) async throws -> SearchResult {
        searchCallCount += 1
        lastSearchFilter = filter
        if shouldThrow { throw NSError(domain: "test", code: -1) }
        return searchResult
    }

    func searchSuggestions(query: String) async throws -> [String] {
        if shouldThrow { throw NSError(domain: "test", code: -1) }
        return suggestions
    }

    func browseHome() async throws -> HomeResult {
        homeCallCount += 1
        if shouldThrow { throw NSError(domain: "test", code: -1) }
        return homeResult
    }

    func getArtist(id: String) async throws -> Artist {
        if shouldThrow { throw NSError(domain: "test", code: -1) }
        return artistResult
            ?? Artist(id: id, name: "Test Artist", thumbnailURL: nil, songs: [], albums: [], singles: [])
    }

    func getAlbum(id: String) async throws -> Album {
        if shouldThrow { throw NSError(domain: "test", code: -1) }
        return albumResult
            ?? Album(id: id, title: "Test Album", artistName: "Artist", artistId: nil, year: nil, thumbnailURL: nil, songs: [])
    }

    func getPlaylist(id: String) async throws -> Playlist {
        if shouldThrow { throw NSError(domain: "test", code: -1) }
        return playlistResult ?? Playlist(id: id, title: "Test Playlist", isLocal: false)
    }
}

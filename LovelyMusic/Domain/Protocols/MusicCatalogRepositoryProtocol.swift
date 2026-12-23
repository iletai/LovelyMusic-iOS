import Foundation
import MusicKit

/// Read-only access to the Apple Music catalog.
protocol MusicCatalogRepositoryProtocol {
    func search(query: String, filter: SearchFilter?) async throws -> SearchResult
    func searchSuggestions(query: String) async throws -> [String]
    func browseHome() async throws -> HomeResult
    func getArtist(id: String) async throws -> Artist
    func getAlbum(id: String) async throws -> Album
    func getPlaylist(id: String) async throws -> Playlist
}

/// Resolves domain song ids to the MusicKit items `ApplicationMusicPlayer` needs.
protocol MusicItemResolving {
    /// Returns MusicKit songs in the order of `ids`; ids that are not in the catalog are dropped.
    func musicKitSongs(ids: [String]) async throws -> [MusicKit.Song]
}

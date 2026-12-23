import Foundation
import MusicKit
import Synchronization

/// Apple Music catalog access through MusicKit. Every item the user sees comes from here.
final class MusicKitCatalogRepository: MusicCatalogRepositoryProtocol, MusicItemResolving, @unchecked Sendable {
    /// MusicKit songs seen in recent responses, so playback does not need a second lookup.
    private let songCache = Mutex<[String: MusicKit.Song]>([:])
    private static let batchSize = 100

    // MARK: - Search

    func search(query: String, filter: SearchFilter?) async throws -> SearchResult {
        var request = MusicCatalogSearchRequest(
            term: query,
            types: [MusicKit.Song.self, MusicKit.Album.self, MusicKit.Artist.self, MusicKit.Playlist.self]
        )
        request.limit = 25
        let response = try await request.response()
        remember(Array(response.songs))
        return SearchResult(
            songs: filter == nil || filter == .songs ? response.songs.map { MusicKitMapper.song($0) } : [],
            albums: filter == nil || filter == .albums ? response.albums.map { MusicKitMapper.album($0) } : [],
            artists: filter == nil || filter == .artists ? response.artists.map(MusicKitMapper.artist) : [],
            playlists: filter == nil || filter == .playlists
                ? response.playlists.map { MusicKitMapper.playlist($0) } : []
        )
    }

    func searchSuggestions(query: String) async throws -> [String] {
        let request = MusicCatalogSearchSuggestionsRequest(term: query, includingTopResultsOfTypes: [])
        return try await request.response().suggestions.map(\.displayTerm)
    }

    // MARK: - Home

    func browseHome() async throws -> HomeResult {
        var sections: [MusicSection] = []

        // Personal recommendations need an Apple Music account; ignore failures for everyone else.
        if let recommendations = try? await MusicPersonalRecommendationsRequest().response().recommendations {
            for recommendation in recommendations {
                let items: [MusicSectionItem] = recommendation.items.compactMap { item in
                    switch item {
                    case .album(let album): return .album(MusicKitMapper.album(album))
                    case .playlist(let playlist): return .playlist(MusicKitMapper.playlist(playlist))
                    default: return nil
                    }
                }
                if let title = recommendation.title, !items.isEmpty {
                    sections.append(MusicSection(title: title, items: items))
                }
            }
        }

        let charts = try await MusicCatalogChartsRequest(
            kinds: [.mostPlayed],
            types: [MusicKit.Song.self, MusicKit.Album.self, MusicKit.Playlist.self]
        ).response()
        for chart in charts.songCharts {
            remember(Array(chart.items))
            sections.append(
                MusicSection(title: chart.title, items: chart.items.map { .song(MusicKitMapper.song($0)) }))
        }
        for chart in charts.albumCharts {
            sections.append(
                MusicSection(title: chart.title, items: chart.items.map { .album(MusicKitMapper.album($0)) }))
        }
        for chart in charts.playlistCharts {
            sections.append(
                MusicSection(title: chart.title, items: chart.items.map { .playlist(MusicKitMapper.playlist($0)) }))
        }
        return HomeResult(sections: sections)
    }

    // MARK: - Details

    func getAlbum(id: String) async throws -> Album {
        let response = try await MusicCatalogResourceRequest<MusicKit.Album>(
            matching: \.id, equalTo: MusicItemID(id)).response()
        let album = try await first(response.items).with([.tracks])
        let songs = songs(from: album.tracks, albumId: id, albumName: album.title)
        return MusicKitMapper.album(album, songs: songs)
    }

    func getArtist(id: String) async throws -> Artist {
        let response = try await MusicCatalogResourceRequest<MusicKit.Artist>(
            matching: \.id, equalTo: MusicItemID(id)).response()
        let item = try await first(response.items).with([.topSongs, .fullAlbums, .singles])
        remember(Array(item.topSongs ?? []))
        var artist = MusicKitMapper.artist(item)
        artist.songs = (item.topSongs ?? []).map { MusicKitMapper.song($0) }
        artist.albums = (item.fullAlbums ?? []).map { MusicKitMapper.album($0) }
        artist.singles = (item.singles ?? []).map { MusicKitMapper.album($0) }
        return artist
    }

    func getPlaylist(id: String) async throws -> Playlist {
        let response = try await MusicCatalogResourceRequest<MusicKit.Playlist>(
            matching: \.id, equalTo: MusicItemID(id)).response()
        let playlist = try await first(response.items).with([.tracks])
        return MusicKitMapper.playlist(playlist, songs: songs(from: playlist.tracks))
    }

    // MARK: - Playback lookup

    func musicKitSongs(ids: [String]) async throws -> [MusicKit.Song] {
        var found = songCache.withLock { cache in ids.reduce(into: [String: MusicKit.Song]()) { $0[$1] = cache[$1] } }
        let missing = ids.filter { found[$0] == nil }
        for start in stride(from: 0, to: missing.count, by: Self.batchSize) {
            let chunk = missing[start..<min(start + Self.batchSize, missing.count)].map { MusicItemID($0) }
            let request = MusicCatalogResourceRequest<MusicKit.Song>(matching: \.id, memberOf: chunk)
            let response = try await request.response()
            remember(Array(response.items))
            for item in response.items { found[item.id.rawValue] = item }
        }
        return ids.compactMap { found[$0] }
    }

    // MARK: - Helpers

    private func first<T>(_ items: MusicItemCollection<T>) throws -> T {
        guard let item = items.first else { throw MusicCatalogError.notFound }
        return item
    }

    private func songs(
        from tracks: MusicItemCollection<Track>?, albumId: String? = nil, albumName: String? = nil
    ) -> [Song] {
        let items: [MusicKit.Song] = (tracks ?? []).compactMap { track in
            if case .song(let song) = track { return song }
            return nil
        }
        remember(items)
        return items.map { MusicKitMapper.song($0, albumId: albumId, albumName: albumName) }
    }

    private func remember(_ items: [MusicKit.Song]) {
        songCache.withLock { cache in
            if cache.count > 500 { cache.removeAll(keepingCapacity: true) }
            for item in items { cache[item.id.rawValue] = item }
        }
    }
}

enum MusicCatalogError: LocalizedError {
    case notFound

    var errorDescription: String? {
        String(localized: "This item is not available in the Apple Music catalog.")
    }
}

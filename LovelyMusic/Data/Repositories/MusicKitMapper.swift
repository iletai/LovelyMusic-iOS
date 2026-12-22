import Foundation
import MusicKit

/// Maps MusicKit catalog items to the app's domain entities.
enum MusicKitMapper {
    private static let artworkSize = 600

    static func artworkURL(_ artwork: Artwork?) -> String? {
        artwork?.url(width: artworkSize, height: artworkSize)?.absoluteString
    }

    static func song(_ item: MusicKit.Song, albumId: String? = nil, albumName: String? = nil) -> Song {
        Song(
            id: item.id.rawValue,
            title: item.title,
            artistName: item.artistName,
            artistId: item.artists?.first?.id.rawValue,
            albumName: albumName ?? item.albumTitle,
            albumId: albumId,
            duration: item.duration.map { Int($0.rounded()) },
            thumbnailURL: artworkURL(item.artwork),
            isExplicit: item.contentRating == .explicit,
            previewURL: item.previewAssets?.first?.url?.absoluteString,
            shareURL: item.url?.absoluteString
        )
    }

    static func album(_ item: MusicKit.Album, songs: [Song] = []) -> Album {
        Album(
            id: item.id.rawValue,
            title: item.title,
            artistName: item.artistName,
            artistId: item.artists?.first?.id.rawValue,
            year: item.releaseDate.map { String(Calendar.current.component(.year, from: $0)) },
            thumbnailURL: artworkURL(item.artwork),
            description: item.editorialNotes?.standard,
            songs: songs
        )
    }

    static func artist(_ item: MusicKit.Artist) -> Artist {
        Artist(
            id: item.id.rawValue,
            name: item.name,
            thumbnailURL: artworkURL(item.artwork),
            description: item.editorialNotes?.standard,
            songs: [],
            albums: [],
            singles: []
        )
    }

    static func playlist(_ item: MusicKit.Playlist, songs: [Song] = []) -> Playlist {
        Playlist(
            id: item.id.rawValue,
            title: item.name,
            thumbnailURL: artworkURL(item.artwork),
            songCount: songs.isEmpty ? nil : songs.count,
            description: item.standardDescription,
            songs: songs,
            isLocal: false
        )
    }
}

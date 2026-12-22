import Foundation

struct Playlist: Identifiable, Hashable {
    let id: String
    var title: String
    let thumbnailURL: String?
    let songCount: Int?
    var description: String?
    var songs: [Song]
    /// True for playlists stored on this device; false for Apple Music playlists.
    let isLocal: Bool

    init(
        id: String = UUID().uuidString,
        title: String,
        thumbnailURL: String? = nil,
        songCount: Int? = nil,
        description: String? = nil,
        songs: [Song] = [],
        isLocal: Bool = true
    ) {
        self.id = id
        self.title = title
        self.thumbnailURL = thumbnailURL
        self.songCount = songCount
        self.description = description
        self.songs = songs
        self.isLocal = isLocal
    }
}

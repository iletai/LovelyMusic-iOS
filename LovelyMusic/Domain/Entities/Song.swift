import Foundation

struct Song: Identifiable, Hashable, Codable {
    /// Apple Music catalog identifier.
    let id: String
    let title: String
    let artistName: String
    let artistId: String?
    let albumName: String?
    let albumId: String?
    let duration: Int?
    let thumbnailURL: String?
    var isExplicit: Bool = false
    /// 30-second preview used when the user has no Apple Music subscription.
    var previewURL: String?
    /// Public Apple Music link used for sharing.
    var shareURL: String?

    /// Public Apple Music link, nil when unknown.
    var link: URL? { shareURL.flatMap(URL.init(string:)) }

    var formattedDuration: String {
        guard let duration else { return "--:--" }
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// Format an arbitrary number of seconds as m:ss
    static func formatTimestamp(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", minutes, secs)
    }

    /// True for identifiers saved by earlier app versions (11-character alphanumeric
    /// ids). Apple Music catalog ids are numeric, so these can never be played.
    var isLegacyIdentifier: Bool {
        id.count == 11 && id.contains { !$0.isNumber }
            && id.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
    }
}

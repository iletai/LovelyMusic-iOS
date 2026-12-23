import os
import Foundation

enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.lovelymusic.app"

    static let audio = Logger(subsystem: subsystem, category: "AudioEngine")
    static let audioSession = Logger(subsystem: subsystem, category: "AudioSession")
    static let player = Logger(subsystem: subsystem, category: "Player")
    static let playlist = Logger(subsystem: subsystem, category: "Playlist")
    static let favorites = Logger(subsystem: subsystem, category: "Favorites")
    static let app = Logger(subsystem: subsystem, category: "App")
    static let ui = Logger(subsystem: subsystem, category: "UI")
    static let nowPlaying = Logger(subsystem: subsystem, category: "NowPlaying")
}

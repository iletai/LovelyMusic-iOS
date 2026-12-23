import SwiftUI

/// Features unlocked by LovelyMusic Pro. Apple Music content itself is never gated.
enum PremiumFeature: String, CaseIterable {
    case syncedLyrics

    var displayName: LocalizedStringKey {
        "Synced Lyrics"
    }

    var description: LocalizedStringKey {
        "Follow along with real-time synced lyrics and translations"
    }

    var iconName: String {
        "quote.bubble.fill"
    }
}

# Tech stack

| Area | Choice |
|---|---|
| Language / UI | Swift, SwiftUI, Observation (`@Observable`) |
| Minimum OS | iOS 18.0 |
| Catalog and playback | MusicKit (`MusicCatalog*Request`, `ApplicationMusicPlayer`, `MusicSubscription`) |
| Preview playback | AVFoundation (`AVPlayer`) |
| Lyrics | LrcLib public API (title, artist, duration only) |
| In-app purchase | StoreKit 2 |
| CarPlay | CarPlay audio scene (`CPListTemplate`, `CPNowPlayingTemplate`) |
| Images | Nuke / NukeUI |
| Project generation | XcodeGen (`project.yml`) |
| Tests | XCTest (`LovelyMusicTests`) |
| Release | fastlane (`fastlane/metadata`) |

No advertising SDK, no analytics SDK, no remote configuration.

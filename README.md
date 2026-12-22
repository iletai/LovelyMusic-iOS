<p align="center">
  <img src="LovelyMusic/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="128" height="128" alt="LovelyMusic App Icon" />
</p>

<h1 align="center">LovelyMusic</h1>

<p align="center">
  A native SwiftUI player for Apple Music, built on Apple's MusicKit.<br>
  Synced lyrics &bull; CarPlay &bull; Local playlists &bull; No ads, no remote configuration.
</p>

## What it does

- Browses the Apple Music catalog (charts, personal recommendations, search, albums, artists, playlists) through `MusicKit`.
- Plays full songs with `ApplicationMusicPlayer` when the user has an Apple Music subscription; otherwise plays 30-second catalog previews and offers Apple's own subscription sheet (`musicSubscriptionOffer`).
- Keeps playlists, likes and history on the device (`UserDefaults`); nothing is uploaded.
- Shows synced lyrics from the community [LrcLib](https://lrclib.net) API (the only paid feature, LovelyMusic Premium).
- Supports CarPlay audio, a sleep timer, a persistent queue and Light/Dark/Pure Black appearance.

Everything the app shows comes from Apple Music. There is no review mode, no hidden feature and no remote feature flag: App Review and users get the same app.

## Requirements

- Xcode 16+, iOS 18.0+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- The **MusicKit** App Service enabled on the App ID `com.lovelymusic.app` (Apple Developer portal > Identifiers > App Services). Without it catalog requests fail with a developer-token error.
- A device or simulator signed in to an Apple ID. Full-song playback needs an Apple Music subscription and a real device.

## Getting started

```bash
cp Secrets.plist.example LovelyMusic/Resources/Secrets.plist   # optional: push dispatcher URL
xcodegen generate
open LovelyMusic.xcodeproj
```

Run the tests from the command line:

```bash
xcodebuild test -scheme LovelyMusic \
  -destination "platform=iOS Simulator,name=iPhone 16 Pro" \
  -only-testing:LovelyMusicTests
```

## Architecture

Clean Architecture with inward-pointing dependencies; see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

| Layer | Contents |
|---|---|
| Domain | Entities (`Song`, `Album`, `Artist`, `Playlist`), repository protocols, use cases |
| Data | `MusicKitCatalogRepository`, local playlist/favorites stores, LrcLib client |
| Core | `AudioEngine` + playback backends, `MusicAccess`, premium (StoreKit 2), theme, timers |
| Presentation | SwiftUI views and `@Observable` view models |

## License

Proprietary, source-available. See [LICENSE](LICENSE).

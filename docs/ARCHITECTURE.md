# Architecture

LovelyMusic is a SwiftUI app (iOS 18+) organised in four layers. Dependencies point inward: Presentation and Data depend on Domain, never the reverse.

```
Presentation (SwiftUI views, @Observable view models)
        |
      Domain (entities, protocols, use cases)
        |
Data (MusicKit repository, local stores, LrcLib)      Core (audio engine, MusicAccess, premium, theme)
```

## Catalog: MusicKit

- `MusicCatalogRepositoryProtocol` is the only way the UI reads the catalog.
- `MusicKitCatalogRepository` implements it with `MusicCatalogSearchRequest`, `MusicCatalogChartsRequest`, `MusicPersonalRecommendationsRequest` and `MusicCatalogResourceRequest`. Results are mapped to domain entities by `MusicKitMapper`.
- The repository also implements `MusicItemResolving`, which turns domain song ids back into MusicKit `Song`s for playback (with a small id cache).

## Access: `MusicAccess`

Single source of truth for `MusicAuthorization.Status` and the user's `MusicSubscription` (`canPlayCatalog`, `canBecomeSubscriber`). `MusicAccessView` shows the pre-prompt ("Continue"), and the Settings hint when access is denied.

## Playback: `AudioEngine`

`AudioEngine` owns the queue and mirrors the state of one `PlaybackBackend`:

| Backend | When | Plays with |
|---|---|---|
| `AppleMusicBackend` | user has an Apple Music subscription | `ApplicationMusicPlayer` (owns Now Playing and remote commands) |
| `PreviewBackend` | no subscription | `AVPlayer` with 30-second catalog previews (needs the `audio` background mode) |

Backends are not observable, so the engine polls a snapshot every 250 ms while a track is loaded. Tests inject a mock backend; nothing touches `ApplicationMusicPlayer.shared` in unit tests.

## Local data

Playlists, favorites, history and the persisted queue are stored in `UserDefaults` as JSON. Song identifiers saved by earlier app versions cannot be played (`Song.isLegacyIdentifier`) and are filtered out.

## Premium

`PremiumManager` (StoreKit 2) unlocks synced lyrics only. Apple Music content is never gated or sold.

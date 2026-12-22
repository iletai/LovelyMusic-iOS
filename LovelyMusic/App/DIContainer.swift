import Foundation
import SwiftUI

@MainActor
@Observable
final class DIContainer {
    /// Shared instance for cross-scene access (CarPlay).
    /// Set automatically during init.
    private(set) static var shared: DIContainer?

    // MARK: - Core
    let themeManager: ThemeManager
    let audioEngine: AudioEngine
    let musicAccess: MusicAccess
    let telemetryManager: TelemetryManager

    // MARK: - Repositories
    let catalogRepository: MusicCatalogRepositoryProtocol
    let playlistRepository: PlaylistRepositoryProtocol
    let lyricsRepository: LyricsRepositoryProtocol
    let favoritesRepository: FavoritesRepositoryProtocol
    let premiumRepository: PremiumRepositoryProtocol
    let pushTokenRepository: PushTokenRepositoryProtocol

    // MARK: - Use Cases
    let searchMusicUseCase: SearchMusicUseCase
    let browseHomeUseCase: BrowseHomeUseCase
    let getArtistUseCase: GetArtistUseCase
    let getAlbumUseCase: GetAlbumUseCase
    let getPlaylistUseCase: GetPlaylistUseCase
    let getLyricsUseCase: GetLyricsUseCase
    let managePlaylistUseCase: ManagePlaylistUseCase
    let manageFavoritesUseCase: ManageFavoritesUseCase
    let managePremiumUseCase: ManagePremiumUseCase
    let registerDeviceTokenUseCase: RegisterDeviceTokenUseCase

    // MARK: - Managers
    let sleepTimerManager: SleepTimerManager
    let premiumManager: PremiumManager
    let apnsManager: APNsManager
    let localizationManager: LocalizationManager
    let scrollDirectionTracker: ScrollDirectionTracker
    let playbackStatePersistence: PlaybackStatePersistence

    // MARK: - ViewModels
    let playerViewModel: PlayerViewModel
    let homeViewModel: HomeViewModel
    let searchViewModel: SearchViewModel
    let libraryViewModel: LibraryViewModel

    // MARK: - Playback Progress (isolated for high-frequency UI)
    let playbackProgress: PlaybackProgress

    /// Builds the dependency graph. There is exactly one wiring: the Apple Music catalog
    /// through MusicKit. Nothing here depends on remote configuration.
    init() {
        self.themeManager = ThemeManager()
        self.telemetryManager = TelemetryManager.shared

        let access = MusicAccess()
        self.musicAccess = access

        let catalogRepo = MusicKitCatalogRepository()
        self.catalogRepository = catalogRepo
        let playlistRepo = LocalPlaylistRepository()
        let lyricsRepo = LrcLibService()
        let favoritesRepo = LocalFavoritesRepository()
        self.playlistRepository = playlistRepo
        self.lyricsRepository = lyricsRepo
        self.favoritesRepository = favoritesRepo
        let pushRepo = PushTokenRepository()
        self.pushTokenRepository = pushRepo

        self.searchMusicUseCase = SearchMusicUseCase(repository: catalogRepo)
        self.browseHomeUseCase = BrowseHomeUseCase(repository: catalogRepo)
        self.getArtistUseCase = GetArtistUseCase(repository: catalogRepo)
        self.getAlbumUseCase = GetAlbumUseCase(repository: catalogRepo)
        self.getPlaylistUseCase = GetPlaylistUseCase(repository: catalogRepo)
        self.getLyricsUseCase = GetLyricsUseCase(repository: lyricsRepo)
        self.managePlaylistUseCase = ManagePlaylistUseCase(repository: playlistRepo)
        self.manageFavoritesUseCase = ManageFavoritesUseCase(repository: favoritesRepo)
        let registerTokenUseCase = RegisterDeviceTokenUseCase(repository: pushRepo)
        self.registerDeviceTokenUseCase = registerTokenUseCase

        let apnsMgr = APNsManager.shared
        // Delegate was already installed in `LovelyMusicApp.init` (early, so a
        // cold-start notification tap is captured). Here we only inject the use case.
        apnsMgr.configureDelegate()
        apnsMgr.injectRegisterUseCase(registerTokenUseCase)
        self.apnsManager = apnsMgr

        self.sleepTimerManager = SleepTimerManager()
        self.localizationManager = LocalizationManager()
        let premiumManager = PremiumManager()
        self.premiumManager = premiumManager
        self.scrollDirectionTracker = ScrollDirectionTracker()
        let persistence = PlaybackStatePersistence()
        self.playbackStatePersistence = persistence

        let engine = AudioEngine(
            appleMusic: AppleMusicBackend(resolver: catalogRepo),
            preview: PreviewBackend(),
            canPlayCatalog: { access.canPlayCatalog }
        )
        engine.playbackStatePersistence = persistence
        self.audioEngine = engine

        let premiumRepo = PremiumRepository(premiumManager: premiumManager)
        self.premiumRepository = premiumRepo
        self.managePremiumUseCase = ManagePremiumUseCase(repository: premiumRepo)

        self.sleepTimerManager.onTimerExpired = { [weak engine] in
            guard let engine, engine.isPlaying else { return }
            engine.playPause()
        }

        self.playerViewModel = PlayerViewModel(
            audioEngine: engine,
            getLyricsUseCase: getLyricsUseCase,
            managePlaylistUseCase: managePlaylistUseCase,
            manageFavoritesUseCase: manageFavoritesUseCase,
            premiumManager: premiumManager,
            telemetryManager: telemetryManager
        )
        self.playerViewModel.restorePersistedPlayback()
        self.homeViewModel = HomeViewModel(browseHomeUseCase: browseHomeUseCase)
        self.searchViewModel = SearchViewModel(
            searchUseCase: searchMusicUseCase, browseHomeUseCase: browseHomeUseCase)
        self.libraryViewModel = LibraryViewModel(
            managePlaylistUseCase: managePlaylistUseCase,
            manageFavoritesUseCase: manageFavoritesUseCase)
        self.playbackProgress = PlaybackProgress(audioEngine: engine)

        Self.shared = self

        // Notify scenes (especially `CarPlaySceneDelegate`) that may have attached
        // before the container existed.
        NotificationCenter.default.post(
            name: .lovelyMusicDIContainerReady,
            object: self
        )
    }
}

extension Notification.Name {
    /// Posted once at the end of `DIContainer.init`, after `Self.shared` is
    /// assigned. Used by `CarPlaySceneDelegate` to recover from a CarPlay
    /// connection that occurs before the container is built.
    static let lovelyMusicDIContainerReady = Notification.Name(
        "com.lovelymusic.diContainerReady"
    )
}

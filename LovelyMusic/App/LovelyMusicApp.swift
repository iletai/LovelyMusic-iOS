import AVFoundation
import Nuke
import SwiftUI

@main
struct LovelyMusicApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    /// DI graph, built synchronously so CarPlay and background launches always find
    /// a non-nil `DIContainer.shared`.
    @State private var diContainer: DIContainer

    /// SplashView dismisses itself after its short animation.
    @State private var showSplash = true

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("disableScreenshots") private var disableScreenshots = false
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // XCUITest snapshot seeding: process launch args before @AppStorage reads.
        if CommandLine.arguments.contains("-hasCompletedOnboarding") {
            UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        }

        // Configure Nuke's shared pipeline: persistent disk cache so images load
        // instantly on relaunch, and progressive decoding for a quicker first paint.
        var config = ImagePipeline.Configuration.withDataCache(
            name: "com.lovelymusic.images",
            sizeLimit: 150 * 1024 * 1024
        )
        config.dataCachePolicy = .storeEncodedImages
        config.isProgressiveDecodingEnabled = true
        config.isStoringPreviewsInMemoryCache = true
        ImagePipeline.shared = ImagePipeline(configuration: config)

        // Install the UNUserNotificationCenter delegate before any DI work so a
        // cold-start tap is delivered to APNsManager as soon as the system invokes it.
        APNsManager.shared.configureDelegate()

        // `App.init` runs on the main thread per SwiftUI contract.
        _diContainer = State(initialValue: MainActor.assumeIsolated { DIContainer() })
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasCompletedOnboarding, !diContainer.musicAccess.isAuthorized {
                    MusicAccessView()
                        .environment(diContainer.musicAccess)
                        .transition(.opacity)
                } else if hasCompletedOnboarding {
                    ContentView()
                        .environment(diContainer)
                        .environment(diContainer.themeManager)
                        .environment(diContainer.playerViewModel)
                        .environment(diContainer.playbackProgress)
                        .environment(diContainer.audioEngine)
                        .environment(diContainer.musicAccess)
                        .environment(diContainer.sleepTimerManager)
                        .environment(diContainer.premiumManager)
                        .environment(diContainer.localizationManager)
                        .environment(diContainer.scrollDirectionTracker)
                        .environment(\.locale, diContainer.localizationManager.locale)
                        .id("\(ObjectIdentifier(diContainer))-\(diContainer.localizationManager.refreshToken)")
                        .screenshotProtected(disableScreenshots)
                        .transition(.opacity)
                } else {
                    OnboardingView {
                        withAnimation(Theme.AnimationPresets.smooth) {
                            hasCompletedOnboarding = true
                        }
                    }
                    .transition(.opacity)
                }

                if showSplash {
                    SplashView {
                        showSplash = false
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
            .animation(Theme.AnimationPresets.smooth, value: showSplash)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    diContainer.audioEngine.savePlaybackState()
                } else if newPhase == .active {
                    // The user may have changed Apple Music access in Settings.
                    diContainer.musicAccess.refreshStatus()
                }
            }
        }
    }
}

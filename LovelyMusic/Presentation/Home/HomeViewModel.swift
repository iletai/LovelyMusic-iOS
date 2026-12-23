import Foundation

@MainActor @Observable
final class HomeViewModel {
    private let browseHomeUseCase: BrowseHomeUseCase

    @ObservationIgnored
    private var loadTask: Task<Void, Never>?
    @ObservationIgnored
    private var settingsObserver: Any?
    @ObservationIgnored
    private var recentlyPlayedObserver: Any?

    /// Recently played songs for "Continue Listening" section
    private(set) var recentlyPlayed: [Song] = []
    /// Whether the user has dismissed the "Continue Listening" card this session
    private(set) var continueListeningDismissed = false
    private(set) var sections: [MusicSection] = []
    private(set) var isLoading = false
    private(set) var error: String?
    /// Timestamp of the most recent successful load. Drives the "Updated …" subtitle.
    private(set) var lastSuccessfulRefreshAt: Date?

    init(browseHomeUseCase: BrowseHomeUseCase) {
        self.browseHomeUseCase = browseHomeUseCase
        settingsObserver = NotificationCenter.default.addObserver(
            forName: .settingsChanged, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        // Auto-refresh recently played when history changes (e.g., user plays a new song)
        recentlyPlayedObserver = NotificationCenter.default.addObserver(
            forName: .recentlyPlayedChanged, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.loadRecentlyPlayed() }
        }
    }

    deinit {
        loadTask?.cancel()
        if let observer = settingsObserver { NotificationCenter.default.removeObserver(observer) }
        if let observer = recentlyPlayedObserver { NotificationCenter.default.removeObserver(observer) }
    }

    func loadHome() {
        loadRecentlyPlayed()
        guard sections.isEmpty else { return }
        load()
    }

    func refresh() {
        loadRecentlyPlayed()
        load()
    }

    private func load() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            isLoading = true
            error = nil
            do {
                let result = try await browseHomeUseCase.execute()
                guard !Task.isCancelled else { return }
                sections = Array(ContentPreferences.filtered(result.sections).prefix(AppConstants.Home.maxSections))
                lastSuccessfulRefreshAt = Date()
            } catch {
                guard !Task.isCancelled else { return }
                Log.ui.error("Home load failed: \(error.localizedDescription, privacy: .public)")
                if sections.isEmpty {
                    self.error = String(localized: "Unable to load music right now. Check your connection and pull to refresh.")
                }
            }
            isLoading = false
        }
    }

    // MARK: - Recently Played

    /// Load recently played songs from local storage for "Continue Listening" section.
    func loadRecentlyPlayed() {
        guard let data = UserDefaults.standard.data(forKey: "recently_played"),
            let songs = try? JSONDecoder().decode([Song].self, from: data)
        else {
            recentlyPlayed = []
            return
        }
        recentlyPlayed = Array(ContentPreferences.filteredSongs(songs.filter { !$0.isLegacyIdentifier }).prefix(4))
    }

    /// Dismiss the "Continue Listening" card for this session
    func dismissContinueListening() {
        continueListeningDismissed = true
    }
}

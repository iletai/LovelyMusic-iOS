import Foundation

@MainActor @Observable
final class SearchViewModel {
    private let searchUseCase: SearchMusicUseCase
    private let browseHomeUseCase: BrowseHomeUseCase

    var query: String = "" {
        didSet { onQueryChanged() }
    }
    private(set) var selectedFilter: SearchFilter?

    private(set) var suggestions: [String] = []
    private(set) var results: SearchResult = .empty
    private(set) var isSearching = false
    private(set) var error: String?
    private(set) var hasCompletedSearch = false
    private(set) var resultRevision = 0

    var showSuggestions: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !hasCompletedSearch && !isSearching && error == nil
    }

    var hasResults: Bool {
        !results.songs.isEmpty || !results.albums.isEmpty
            || !results.artists.isEmpty || !results.playlists.isEmpty
    }

    private(set) var searchHistory: [String] = []
    private(set) var exploreSections: [MusicSection] = []
    private(set) var isLoadingExplore = false

    private nonisolated static let historyKey = "search_history"

    private func loadHistory() {
        // Migrate from legacy key if needed
        let defaults = UserDefaults.standard
        if let legacy = defaults.stringArray(forKey: "searchHistory"), !legacy.isEmpty,
            defaults.stringArray(forKey: Self.historyKey) == nil
        {
            defaults.set(Array(legacy.prefix(20)), forKey: Self.historyKey)
            defaults.removeObject(forKey: "searchHistory")
        }
        searchHistory = defaults.stringArray(forKey: Self.historyKey) ?? []
    }

    func addToHistory(_ query: String) {
        guard !UserDefaults.standard.bool(forKey: "pauseSearchHistory") else { return }

        var history = searchHistory
        history.removeAll { $0 == query }
        history.insert(query, at: 0)
        if history.count > 20 { history = Array(history.prefix(20)) }
        searchHistory = history
        // M-01: Move UserDefaults write off main thread
        Task.detached(priority: .utility) {
            UserDefaults.standard.set(history, forKey: SearchViewModel.historyKey)
        }
    }

    /// Remove a single entry from search history
    func deleteFromHistory(_ term: String) {
        searchHistory.removeAll { $0 == term }
        Task.detached(priority: .utility) { [history = self.searchHistory] in
            UserDefaults.standard.set(history, forKey: SearchViewModel.historyKey)
        }
    }

    func clearHistory() {
        searchHistory = []
        // M-01: Move UserDefaults write off main thread
        Task.detached(priority: .utility) {
            UserDefaults.standard.removeObject(forKey: SearchViewModel.historyKey)
        }
    }

    @ObservationIgnored
    private var searchTask: Task<Void, Never>?
    @ObservationIgnored
    private var searchExecuteTask: Task<Void, Never>?
    @ObservationIgnored
    private var requestGeneration = 0
    @ObservationIgnored
    private var shouldApplyDefaultFilter = true
    @ObservationIgnored
    private var exploreTask: Task<Void, Never>?

    init(searchUseCase: SearchMusicUseCase, browseHomeUseCase: BrowseHomeUseCase) {
        self.searchUseCase = searchUseCase
        self.browseHomeUseCase = browseHomeUseCase
        loadHistory()
    }

    deinit {
        searchTask?.cancel()
        searchExecuteTask?.cancel()
        exploreTask?.cancel()
    }

    // MARK: - Actions

    func search() {
        let submittedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !submittedQuery.isEmpty else { return }

        searchTask?.cancel()
        if selectedFilter == nil, shouldApplyDefaultFilter {
            selectedFilter = .songs
        }
        let submittedFilter = selectedFilter

        invalidateResultRequests()
        let generation = requestGeneration
        suggestions = []
        results = .empty
        hasCompletedSearch = false
        isSearching = true
        error = nil

        searchExecuteTask = Task { [weak self] in
            guard let self, !Task.isCancelled, requestGeneration == generation else { return }
            defer {
                if requestGeneration == generation {
                    isSearching = false
                }
            }

            do {
                let result = try await searchUseCase.execute(
                    query: submittedQuery,
                    filter: submittedFilter
                )
                guard !Task.isCancelled, requestGeneration == generation else { return }

                results = normalizedResult(ContentPreferences.filtered(result))
                hasCompletedSearch = true
                resultRevision &+= 1
                addToHistory(submittedQuery)
            } catch {
                guard !Task.isCancelled, requestGeneration == generation else { return }
                self.error = error.localizedDescription
                hasCompletedSearch = true
            }
        }
    }

    func selectSuggestion(_ suggestion: String) {
        query = suggestion
        search()
    }

    func selectFilter(_ filter: SearchFilter?) {
        selectedFilter = filter
        shouldApplyDefaultFilter = false
    }

    func resetFilterToDefault() {
        selectedFilter = nil
        shouldApplyDefaultFilter = true
    }

    func clearSearch() {
        query = ""
        resetFilterToDefault()
    }

    func loadExplore() {
        guard exploreSections.isEmpty else { return }
        exploreTask?.cancel()
        exploreTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            isLoadingExplore = true
            do {
                let result = try await browseHomeUseCase.execute()
                guard !Task.isCancelled else { return }
                exploreSections = Array(result.sections.prefix(3))
            } catch {
                guard !Task.isCancelled else { return }
                Log.ui.error("Failed to load explore content: \(error)")
            }
            isLoadingExplore = false
        }
    }

    // MARK: - Private

    private func invalidateResultRequests() {
        requestGeneration &+= 1
        searchExecuteTask?.cancel()
        searchExecuteTask = nil
        isSearching = false
    }

    private func normalizedResult(_ result: SearchResult) -> SearchResult {
        SearchResult(
            songs: unique(result.songs, by: \.id),
            albums: unique(result.albums, by: \.id),
            artists: unique(result.artists, by: \.id),
            playlists: unique(result.playlists, by: \.id)
        )
    }

    private func unique<Element>(
        _ elements: [Element],
        by id: KeyPath<Element, String>
    ) -> [Element] {
        var seen = Set<String>()
        return elements.filter { seen.insert($0[keyPath: id]).inserted }
    }

    private func onQueryChanged() {
        searchTask?.cancel()
        invalidateResultRequests()
        suggestions = []
        results = .empty
        hasCompletedSearch = false
        error = nil

        let suggestionQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !suggestionQuery.isEmpty else {
            resetFilterToDefault()
            return
        }

        let generation = requestGeneration
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard let self, !Task.isCancelled else { return }
            await fetchSuggestions(query: suggestionQuery, generation: generation)
        }
    }

    private func fetchSuggestions(query: String, generation: Int) async {
        guard !Task.isCancelled, requestGeneration == generation else { return }
        do {
            let result = try await searchUseCase.suggestions(query: query)
            guard !Task.isCancelled, requestGeneration == generation else { return }
            suggestions = result
        } catch {
            guard !Task.isCancelled, requestGeneration == generation else { return }
            Log.ui.error("Failed to fetch suggestions: \(error)")
        }
    }
}

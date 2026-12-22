import Foundation

final class SearchMusicUseCase {
    private let repository: MusicCatalogRepositoryProtocol

    init(repository: MusicCatalogRepositoryProtocol) {
        self.repository = repository
    }

    func execute(query: String, filter: SearchFilter? = nil) async throws -> SearchResult {
        try await repository.search(query: query, filter: filter)
    }

    func suggestions(query: String) async throws -> [String] {
        try await repository.searchSuggestions(query: query)
    }
}

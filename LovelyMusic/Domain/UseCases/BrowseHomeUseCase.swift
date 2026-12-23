import Foundation

final class BrowseHomeUseCase {
    private let repository: MusicCatalogRepositoryProtocol

    init(repository: MusicCatalogRepositoryProtocol) {
        self.repository = repository
    }

    func execute() async throws -> HomeResult {
        try await repository.browseHome()
    }
}

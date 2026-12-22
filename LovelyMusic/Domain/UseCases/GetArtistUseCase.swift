import Foundation

final class GetArtistUseCase {
    private let repository: MusicCatalogRepositoryProtocol

    init(repository: MusicCatalogRepositoryProtocol) {
        self.repository = repository
    }

    func execute(id: String) async throws -> Artist {
        try await repository.getArtist(id: id)
    }
}

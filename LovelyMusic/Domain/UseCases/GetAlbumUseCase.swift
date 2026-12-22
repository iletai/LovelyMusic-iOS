import Foundation

final class GetAlbumUseCase {
    private let repository: MusicCatalogRepositoryProtocol

    init(repository: MusicCatalogRepositoryProtocol) {
        self.repository = repository
    }

    func execute(id: String) async throws -> Album {
        try await repository.getAlbum(id: id)
    }
}

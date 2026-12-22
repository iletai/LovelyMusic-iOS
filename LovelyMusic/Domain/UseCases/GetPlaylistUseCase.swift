import Foundation

final class GetPlaylistUseCase {
    private let repository: MusicCatalogRepositoryProtocol

    init(repository: MusicCatalogRepositoryProtocol) {
        self.repository = repository
    }

    func execute(id: String) async throws -> Playlist {
        try await repository.getPlaylist(id: id)
    }
}

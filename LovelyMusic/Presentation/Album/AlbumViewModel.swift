import Foundation

@MainActor @Observable
final class AlbumViewModel {
    private let getAlbumUseCase: GetAlbumUseCase

    @ObservationIgnored
    private var loadTask: Task<Void, Never>?

    private(set) var album: Album?
    private(set) var isLoading = false
    private(set) var error: String?

    init(getAlbumUseCase: GetAlbumUseCase) {
        self.getAlbumUseCase = getAlbumUseCase
    }

    deinit {
        loadTask?.cancel()
    }

    func loadAlbum(browseId: String) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            isLoading = true
            error = nil
            do {
                let result = try await getAlbumUseCase.execute(id: browseId)
                guard !Task.isCancelled else { return }
                self.album = result
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            isLoading = false
        }
    }
}

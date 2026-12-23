import Foundation

@MainActor @Observable
final class ArtistViewModel {
    private let getArtistUseCase: GetArtistUseCase

    @ObservationIgnored
    private var loadTask: Task<Void, Never>?

    private(set) var artist: Artist?
    private(set) var isLoading = false
    private(set) var error: String?

    init(getArtistUseCase: GetArtistUseCase) {
        self.getArtistUseCase = getArtistUseCase
    }

    deinit {
        loadTask?.cancel()
    }

    func loadArtist(browseId: String) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            isLoading = true
            error = nil
            do {
                let result = try await getArtistUseCase.execute(id: browseId)
                guard !Task.isCancelled else { return }
                self.artist = result
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            isLoading = false
        }
    }
}

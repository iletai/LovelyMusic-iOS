import MusicKit
import Observation

/// Apple Music authorization and subscription state, the single source of truth for
/// "what can this user play". Everything the UI offers depends only on this state.
@MainActor @Observable
final class MusicAccess {
    private(set) var status: MusicAuthorization.Status
    /// True when the user can stream full catalog tracks.
    private(set) var canPlayCatalog = false
    /// True when Apple can offer the user an Apple Music subscription.
    private(set) var canBecomeSubscriber = false

    @ObservationIgnored private var subscriptionTask: Task<Void, Never>?

    init(status: MusicAuthorization.Status = MusicAuthorization.currentStatus) {
        self.status = status
    }

    var isAuthorized: Bool { status == .authorized }

    /// Shows the system Apple Music prompt (only when the status is still undetermined).
    func requestAuthorization() async {
        status = await MusicAuthorization.request()
        startObservingSubscription()
    }

    /// Re-reads the authorization status, e.g. after returning from Settings.
    func refreshStatus() {
        status = MusicAuthorization.currentStatus
        startObservingSubscription()
    }

    private func startObservingSubscription() {
        subscriptionTask?.cancel()
        guard isAuthorized else {
            canPlayCatalog = false
            canBecomeSubscriber = false
            return
        }
        subscriptionTask = Task { [weak self] in
            for await subscription in MusicSubscription.subscriptionUpdates {
                guard let self else { return }
                self.canPlayCatalog = subscription.canPlayCatalogContent
                self.canBecomeSubscriber = subscription.canBecomeSubscriber
            }
        }
    }
}

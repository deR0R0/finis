import FinisCore
import Observation

/// Observable mirror of `PlayerStore.profile` for the views; the store stays the only owner.
@MainActor
@Observable
final class PlayerModel {
    private(set) var profile: PlayerProfile
    private(set) var errorMessage: String?

    private let store: PlayerStore

    init(store: PlayerStore) {
        self.store = store
        profile = store.profile
        store.onChange = { [weak self] profile in
            self?.profile = profile
        }
    }

    var collectedCount: Int {
        PlanetCatalog.all.count(where: { profile.owns($0.id) })
    }

    func setFocusPlanet(_ planet: PlanetID) {
        do {
            try store.setFocusPlanet(planet)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func dismissError() {
        errorMessage = nil
    }
}

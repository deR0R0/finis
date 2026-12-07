import FinisCore
import Observation

@MainActor
@Observable
final class ShopViewModel {
    private(set) var errorMessage: String?

    private let engine: ChestEngine

    init(engine: ChestEngine) {
        self.engine = engine
    }

    func open(_ tier: ChestTier) -> PlanetID? {
        do {
            return try engine.open(tier)
        } catch {
            errorMessage = switch error {
            case .insufficientAsteroids: "You need \(tier.cost) asteroids to open the \(tier.name)."
            case .collectionComplete: "You already own every world."
            case .saveFailed: "Your collection couldn’t be saved. Please try again."
            }
            return nil
        }
    }

    func dismissError() {
        errorMessage = nil
    }
}

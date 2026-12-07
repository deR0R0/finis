import Foundation
import FinisCore
import Observation

struct ChestReveal: Equatable, Identifiable {
    let id = UUID()
    let collectible: CollectibleID
    let tier: ChestTier
}

@MainActor
@Observable
final class ShopViewModel {
    /// The chest being revealed; shown full-window above everything else.
    private(set) var reveal: ChestReveal?
    private(set) var errorMessage: String?

    private let engine: ChestEngine

    init(engine: ChestEngine) {
        self.engine = engine
    }

    func open(_ tier: ChestTier) {
        guard reveal == nil else { return }
        do {
            reveal = ChestReveal(collectible: try engine.open(tier), tier: tier)
        } catch {
            errorMessage = switch error {
            case .insufficientAsteroids: "You need \(tier.cost) asteroids to open the \(tier.name)."
            case .collectionComplete: "You already own every planet variant."
            case .saveFailed: "Your collection couldn’t be saved. Please try again."
            }
        }
    }

    func dismissReveal() {
        reveal = nil
    }

    func dismissError() {
        errorMessage = nil
    }
}

import Foundation

@MainActor
public final class ChestEngine {
    private let playerStore: PlayerStore
    private let dateProvider: any DateProvider
    private var generator: any RandomNumberGenerator

    public init(
        playerStore: PlayerStore,
        dateProvider: any DateProvider,
        generator: any RandomNumberGenerator = SystemRandomNumberGenerator()
    ) {
        self.playerStore = playerStore
        self.dateProvider = dateProvider
        self.generator = generator
    }

    /// Spends the tier's cost and unlocks a collectible the player doesn't own, in a single
    /// profile update.
    public func open(_ tier: ChestTier) throws(ChestError) -> CollectibleID {
        let profile = playerStore.profile
        if let error = profile.chestError(for: tier) { throw error }
        guard let collectible = tier.draw(from: profile.unownedCollectibles, using: &generator) else {
            throw .collectionComplete
        }
        let date = dateProvider.now()
        do {
            try playerStore.update { profile in
                profile.asteroids -= tier.cost
                profile.unlock(collectible, at: date)
            }
        } catch {
            throw .saveFailed
        }
        return collectible
    }
}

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

    /// Spends the tier's cost and unlocks a planet the player doesn't own yet, in a single
    /// profile update.
    public func open(_ tier: ChestTier) throws(ChestError) -> PlanetID {
        let profile = playerStore.profile
        if let error = profile.chestError(for: tier) { throw error }
        guard let planet = tier.draw(from: profile.unownedPlanets, using: &generator) else {
            throw .collectionComplete
        }
        let date = dateProvider.now()
        do {
            try playerStore.update { profile in
                profile.asteroids -= tier.cost
                profile.unlock(planet.id, at: date)
            }
        } catch {
            throw .saveFailed
        }
        return planet.id
    }
}

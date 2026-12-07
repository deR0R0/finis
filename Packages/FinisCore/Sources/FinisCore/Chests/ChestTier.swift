import Foundation

public enum ChestTier: Int, CaseIterable, Codable, Sendable, Identifiable {
    case supplyPod
    case expeditionCache
    case deepSpaceVault

    public var id: Self { self }

    public var name: String {
        switch self {
        case .supplyPod: "Supply Pod"
        case .expeditionCache: "Expedition Cache"
        case .deepSpaceVault: "Deep Space Vault"
        }
    }

    public var cost: Int {
        switch self {
        case .supplyPod: 175
        case .expeditionCache: 525
        case .deepSpaceVault: 1_400
        }
    }

    /// Drop chance per rarity, in percent. Sums to 100.
    public var odds: [PlanetRarity: Int] {
        switch self {
        case .supplyPod: [.common: 70, .rare: 25, .epic: 5, .legendary: 0]
        case .expeditionCache: [.common: 35, .rare: 40, .epic: 20, .legendary: 5]
        case .deepSpaceVault: [.common: 0, .rare: 30, .epic: 45, .legendary: 25]
        }
    }

    /// The odds restricted to `available` rarities, which implicitly renormalizes them.
    /// If every available rarity has zero odds in this tier, they become equally likely.
    public func weights(available: Set<PlanetRarity>) -> [PlanetRarity: Int] {
        let weighted = odds.filter { available.contains($0.key) && $0.value > 0 }
        guard weighted.isEmpty else { return weighted }
        return Dictionary(uniqueKeysWithValues: available.map { ($0, 1) })
    }

    /// Draws one of `candidates`: rolls a rarity with this tier's weights, picks a planet of
    /// that rarity uniformly, then rolls one of its candidate variants by drop weight.
    /// Returns `nil` only when `candidates` is empty.
    public func draw(
        from candidates: [CollectibleID],
        using generator: inout some RandomNumberGenerator
    ) -> CollectibleID? {
        let byRarity = Dictionary(grouping: candidates) { $0.rarity }
        let rarityWeights = weights(available: Set(byRarity.keys.compactMap { $0 }))
        let rarities = PlanetRarity.allCases.compactMap { rarity in rarityWeights[rarity].map { (rarity, $0) } }
        guard let rarity = Self.pick(rarities, using: &generator),
              let pool = byRarity[rarity] else { return nil }
        var planets: [PlanetID] = []
        for id in pool where !planets.contains(id.planet) {
            planets.append(id.planet)
        }
        guard let planet = planets.randomElement(using: &generator) else { return nil }
        let variants = pool.filter { $0.planet == planet }.map { ($0, $0.variant.dropWeight) }
        return Self.pick(variants, using: &generator)
    }

    private static func pick<Value>(
        _ weighted: [(Value, Int)],
        using generator: inout some RandomNumberGenerator
    ) -> Value? {
        let total = weighted.reduce(0) { $0 + max(0, $1.1) }
        guard total > 0 else { return weighted.first?.0 }
        var roll = Int.random(in: 0..<total, using: &generator)
        for (value, weight) in weighted where weight > 0 {
            if roll < weight { return value }
            roll -= weight
        }
        return nil
    }
}

public enum ChestError: Error, Equatable, Sendable {
    case insufficientAsteroids
    case collectionComplete
    case saveFailed
}

public extension PlayerProfile {
    var unownedCollectibles: [CollectibleID] {
        CollectibleID.all.filter { !owns($0) }
    }

    /// Every planet + variant is owned.
    var isCollectionComplete: Bool {
        unownedCollectibles.isEmpty
    }

    /// Why `tier` can't be opened right now, or `nil` if it can.
    func chestError(for tier: ChestTier) -> ChestError? {
        if isCollectionComplete { return .collectionComplete }
        if asteroids < tier.cost { return .insufficientAsteroids }
        return nil
    }
}

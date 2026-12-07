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

    /// Rolls a rarity among `candidates` with this tier's weights, then picks uniformly
    /// among the candidates of that rarity. Returns `nil` only when `candidates` is empty.
    public func draw(from candidates: [Planet], using generator: inout some RandomNumberGenerator) -> Planet? {
        let weights = weights(available: Set(candidates.map(\.rarity)))
        let total = weights.values.reduce(0, +)
        guard total > 0 else { return nil }
        var roll = Int.random(in: 0..<total, using: &generator)
        for rarity in PlanetRarity.allCases {
            guard let weight = weights[rarity] else { continue }
            if roll < weight {
                return candidates.filter { $0.rarity == rarity }.randomElement(using: &generator)
            }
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
    var unownedPlanets: [Planet] {
        PlanetCatalog.all.filter { !owns($0.id) }
    }

    var isCollectionComplete: Bool {
        unownedPlanets.isEmpty
    }

    /// Why `tier` can't be opened right now, or `nil` if it can.
    func chestError(for tier: ChestTier) -> ChestError? {
        if isCollectionComplete { return .collectionComplete }
        if asteroids < tier.cost { return .insufficientAsteroids }
        return nil
    }
}

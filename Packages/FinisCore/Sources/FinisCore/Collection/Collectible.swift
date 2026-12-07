import Foundation

/// A collectible: one variant of one catalog planet. The player owns each at most once.
public struct CollectibleID: Hashable, Codable, Sendable {
    public let planet: PlanetID
    public let variant: PlanetVariant

    public init(planet: PlanetID, variant: PlanetVariant = .standard) {
        self.planet = planet
        self.variant = variant
    }

    /// The free starter: permanent, unlimited uses, 1.0×.
    public static let starter = CollectibleID(planet: .earth)

    /// Every collectible, grouped by planet in catalog order, variants in declaration order.
    public static let all: [CollectibleID] = PlanetCatalog.all.flatMap { planet in
        PlanetVariant.allCases.map { CollectibleID(planet: planet.id, variant: $0) }
    }

    public var isStarter: Bool { self == Self.starter }

    public var rarity: PlanetRarity? { PlanetCatalog.planet(planet)?.rarity }

    /// Asteroid multiplier: rarity × variant, or 1.0 for the starter.
    public var multiplier: Double {
        guard !isStarter, let rarity else { return 1 }
        return (rarity.multiplier * variant.multiplier * 10_000).rounded() / 10_000
    }

    /// Uses granted when unlocked; `nil` means unlimited.
    public var startingUses: Int? {
        isStarter ? nil : rarity?.startingUses
    }
}

public extension PlanetRarity {
    var multiplier: Double {
        switch self {
        case .common: 1.1
        case .rare: 1.25
        case .epic: 1.5
        case .legendary: 2.0
        }
    }

    var startingUses: Int {
        switch self {
        case .common: 20
        case .rare: 15
        case .epic: 12
        case .legendary: 10
        }
    }
}

public struct OwnedCollectible: Codable, Equatable, Sendable {
    public let id: CollectibleID
    public let unlockedAt: Date
    /// Completed sessions left before the collectible is revoked; `nil` means unlimited.
    public internal(set) var usesRemaining: Int?

    public init(id: CollectibleID, unlockedAt: Date, usesRemaining: Int? = nil) {
        self.id = id
        self.unlockedAt = unlockedAt
        self.usesRemaining = usesRemaining
    }

    public var isLastUse: Bool { usesRemaining == 1 }
}

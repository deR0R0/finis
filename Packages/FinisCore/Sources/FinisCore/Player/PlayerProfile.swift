import Foundation

/// The player's persisted state. Each collectible (planet + variant) is owned at most once;
/// owned collectibles run out of uses and are revoked, except the permanent starter.
public struct PlayerProfile: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 2

    public var schemaVersion: Int
    public var asteroids: Int
    public var completedSessionCount: Int
    public var totalFocusedSeconds: TimeInterval
    public var activeSession: FocusSession?
    /// Owned collectibles in unlock order; the starter is always first.
    public private(set) var collectibles: [OwnedCollectible]
    /// The collectible shown on the Focus page; always owned.
    public private(set) var focus: CollectibleID
    /// Planets of which at least one variant has ever been owned, even if since revoked.
    public private(set) var discoveredPlanets: Set<PlanetID>

    public init(
        asteroids: Int = 0,
        completedSessionCount: Int = 0,
        totalFocusedSeconds: TimeInterval = 0,
        activeSession: FocusSession? = nil,
        collectibles: [OwnedCollectible] = [],
        focus: CollectibleID = .starter,
        discoveredPlanets: Set<PlanetID> = [],
        createdAt: Date = Date()
    ) {
        schemaVersion = Self.currentSchemaVersion
        self.asteroids = asteroids
        self.completedSessionCount = completedSessionCount
        self.totalFocusedSeconds = totalFocusedSeconds
        self.activeSession = activeSession
        self.collectibles = []
        self.focus = .starter
        self.discoveredPlanets = []
        normalize(collectibles: collectibles, focus: focus, discovered: discoveredPlanets, createdAt: createdAt)
    }

    public var focusCollectible: OwnedCollectible {
        owned(focus) ?? collectibles[0]
    }

    public func owned(_ id: CollectibleID) -> OwnedCollectible? {
        collectibles.first { $0.id == id }
    }

    public func owns(_ id: CollectibleID) -> Bool {
        owned(id) != nil
    }

    public func ownedVariants(of planet: PlanetID) -> [OwnedCollectible] {
        collectibles.filter { $0.id.planet == planet }
    }

    public func hasDiscovered(_ planet: PlanetID) -> Bool {
        discoveredPlanets.contains(planet)
    }

    /// Adds a catalog collectible with its starting uses. Returns `false`, changing nothing,
    /// if it's already owned or unknown.
    @discardableResult
    public mutating func unlock(_ id: CollectibleID, at date: Date) -> Bool {
        guard PlanetCatalog.planet(id.planet) != nil, !owns(id) else { return false }
        collectibles.append(OwnedCollectible(id: id, unlockedAt: date, usesRemaining: id.startingUses))
        discoveredPlanets.insert(id.planet)
        return true
    }

    /// Returns `false`, changing nothing, if the collectible isn't owned.
    @discardableResult
    public mutating func setFocus(_ id: CollectibleID) -> Bool {
        guard owns(id) else { return false }
        focus = id
        return true
    }

    /// Sets the remaining uses of a limited collectible, clamped to 1...startingUses.
    /// Returns `false` for unowned or unlimited collectibles.
    @discardableResult
    public mutating func setUsesRemaining(_ uses: Int, for id: CollectibleID) -> Bool {
        guard let index = collectibles.firstIndex(where: { $0.id == id }),
              let maximum = id.startingUses else { return false }
        collectibles[index].usesRemaining = min(maximum, max(1, uses))
        return true
    }

    /// Records a completed session focused with `collectible` (falling back to the starter
    /// if it's no longer owned): awards the multiplied reward, consumes one use, and
    /// revokes the collectible when its uses run out.
    public mutating func completeSession(
        _ session: FocusSession,
        at date: Date,
        rewardPolicy: some RewardPolicy
    ) -> SessionOutcome {
        let used = session.collectible.flatMap(owned) ?? collectibles[0]
        let multiplier = used.id.multiplier
        let earned = rewardPolicy.asteroids(forFocusedDuration: session.plannedDuration, multiplier: multiplier)
        var revoked = false
        if let index = collectibles.firstIndex(where: { $0.id == used.id }),
           let uses = collectibles[index].usesRemaining {
            if uses <= 1 {
                collectibles.remove(at: index)
                revoked = true
                if focus == used.id { focus = .starter }
            } else {
                collectibles[index].usesRemaining = uses - 1
            }
        }
        asteroids += earned
        completedSessionCount += 1
        totalFocusedSeconds += session.plannedDuration
        if activeSession?.id == session.id { activeSession = nil }
        return SessionOutcome(
            session: session,
            completedAt: date,
            collectible: used.id,
            multiplier: multiplier,
            asteroidsEarned: earned,
            collectibleRevoked: revoked
        )
    }

    private mutating func normalize(
        collectibles candidates: [OwnedCollectible],
        focus candidate: CollectibleID,
        discovered: Set<PlanetID>,
        createdAt: Date
    ) {
        var seen = Set<CollectibleID>()
        collectibles = candidates.compactMap { item in
            guard !item.id.isStarter, PlanetCatalog.planet(item.id.planet) != nil,
                  let maximum = item.id.startingUses, seen.insert(item.id).inserted else { return nil }
            var item = item
            item.usesRemaining = min(maximum, item.usesRemaining ?? maximum)
            return (item.usesRemaining ?? 0) > 0 ? item : nil
        }
        let starterDate = candidates.first { $0.id.isStarter }?.unlockedAt
            ?? Date(timeIntervalSince1970: createdAt.timeIntervalSince1970.rounded(.down))
        collectibles.insert(OwnedCollectible(id: .starter, unlockedAt: starterDate), at: 0)
        discoveredPlanets = discovered.union(collectibles.map(\.id.planet))
            .filter { PlanetCatalog.planet($0) != nil }
        focus = owns(candidate) ? candidate : .starter
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case asteroids
        case legacyCoins = "coins"
        case completedSessionCount
        case totalFocusedSeconds
        case activeSession
        case collectibles
        case focus
        case discoveredPlanets
        case legacyOwnedPlanets = "ownedPlanets"
        case legacyFocusPlanet = "focusPlanet"
    }

    private struct LegacyOwnedPlanet: Decodable {
        let id: PlanetID
        let unlockedAt: Date
    }

    /// Decodes an element if possible, so one unreadable entry doesn't discard the rest.
    private struct Lossy<Value: Decodable>: Decodable {
        let value: Value?

        init(from decoder: Decoder) throws {
            value = try? Value(from: decoder)
        }
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = Self.currentSchemaVersion
        asteroids = try values.decodeIfPresent(Int.self, forKey: .asteroids)
            ?? values.decodeIfPresent(Int.self, forKey: .legacyCoins)
            ?? 0
        completedSessionCount = try values.decodeIfPresent(Int.self, forKey: .completedSessionCount) ?? 0
        totalFocusedSeconds = try values.decodeIfPresent(TimeInterval.self, forKey: .totalFocusedSeconds) ?? 0
        activeSession = try? values.decodeIfPresent(FocusSession.self, forKey: .activeSession)
        collectibles = []
        focus = .starter
        discoveredPlanets = []

        let owned: [OwnedCollectible]
        if values.contains(.collectibles) {
            owned = try values.decode([Lossy<OwnedCollectible>].self, forKey: .collectibles).compactMap(\.value)
        } else {
            owned = (try values.decodeIfPresent([Lossy<LegacyOwnedPlanet>].self, forKey: .legacyOwnedPlanets) ?? [])
                .compactMap(\.value)
                .map { OwnedCollectible(id: CollectibleID(planet: $0.id), unlockedAt: $0.unlockedAt) }
        }
        let focus = try (try? values.decodeIfPresent(CollectibleID.self, forKey: .focus))
            ?? values.decodeIfPresent(PlanetID.self, forKey: .legacyFocusPlanet).map { CollectibleID(planet: $0) }
            ?? .starter
        let discovered = try values.decodeIfPresent([PlanetID].self, forKey: .discoveredPlanets) ?? []
        normalize(collectibles: owned, focus: focus, discovered: Set(discovered), createdAt: Date())
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(schemaVersion, forKey: .schemaVersion)
        try values.encode(asteroids, forKey: .asteroids)
        try values.encode(completedSessionCount, forKey: .completedSessionCount)
        try values.encode(totalFocusedSeconds, forKey: .totalFocusedSeconds)
        try values.encodeIfPresent(activeSession, forKey: .activeSession)
        try values.encode(collectibles, forKey: .collectibles)
        try values.encode(focus, forKey: .focus)
        try values.encode(discoveredPlanets.sorted { $0.rawValue < $1.rawValue }, forKey: .discoveredPlanets)
    }
}

import Foundation

public struct OwnedPlanet: Codable, Equatable, Sendable {
    public let id: PlanetID
    public let unlockedAt: Date

    public init(id: PlanetID, unlockedAt: Date) {
        self.id = id
        self.unlockedAt = unlockedAt
    }
}

/// The player's persisted state. Ownership is append-only and duplicate-free: each planet
/// can be owned at most once, and Earth is always owned as the free starter planet.
public struct PlayerProfile: Codable, Equatable, Sendable {
    public static let starterPlanet = PlanetID.earth

    public var schemaVersion: Int
    public var asteroids: Int
    public var completedSessionCount: Int
    public var totalFocusedSeconds: TimeInterval
    public var activeSession: FocusSession?
    /// Owned planets in unlock order.
    public private(set) var ownedPlanets: [OwnedPlanet]
    /// The planet shown on the Focus page; always an owned planet.
    public private(set) var focusPlanet: PlanetID

    public init(
        schemaVersion: Int = 1,
        asteroids: Int = 0,
        completedSessionCount: Int = 0,
        totalFocusedSeconds: TimeInterval = 0,
        activeSession: FocusSession? = nil,
        ownedPlanets: [OwnedPlanet] = [],
        focusPlanet: PlanetID = starterPlanet,
        createdAt: Date = Date()
    ) {
        self.schemaVersion = schemaVersion
        self.asteroids = asteroids
        self.completedSessionCount = completedSessionCount
        self.totalFocusedSeconds = totalFocusedSeconds
        self.activeSession = activeSession
        self.ownedPlanets = []
        self.focusPlanet = Self.starterPlanet
        normalize(ownedPlanets: ownedPlanets, focusPlanet: focusPlanet, createdAt: createdAt)
    }

    public func owns(_ planet: PlanetID) -> Bool {
        ownedPlanets.contains { $0.id == planet }
    }

    /// Adds a catalog planet to the collection. Returns `false`, changing nothing, if the
    /// planet is already owned or unknown.
    @discardableResult
    public mutating func unlock(_ planet: PlanetID, at date: Date) -> Bool {
        guard PlanetCatalog.planet(planet) != nil, !owns(planet) else { return false }
        ownedPlanets.append(OwnedPlanet(id: planet, unlockedAt: date))
        return true
    }

    /// Returns `false`, changing nothing, if the planet isn't owned.
    @discardableResult
    public mutating func setFocusPlanet(_ planet: PlanetID) -> Bool {
        guard owns(planet), PlanetCatalog.planet(planet) != nil else { return false }
        focusPlanet = planet
        return true
    }

    public mutating func record(_ outcome: SessionOutcome) {
        asteroids += outcome.asteroidsEarned
        completedSessionCount += 1
        totalFocusedSeconds += outcome.session.plannedDuration
    }

    private mutating func normalize(ownedPlanets candidates: [OwnedPlanet], focusPlanet candidate: PlanetID, createdAt: Date) {
        var seen = Set<PlanetID>()
        ownedPlanets = candidates.filter { seen.insert($0.id).inserted }
        if !owns(Self.starterPlanet) {
            let wholeSeconds = Date(timeIntervalSince1970: createdAt.timeIntervalSince1970.rounded(.down))
            ownedPlanets.insert(OwnedPlanet(id: Self.starterPlanet, unlockedAt: wholeSeconds), at: 0)
        }
        if !setFocusPlanet(candidate) {
            focusPlanet = Self.starterPlanet
        }
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case asteroids
        case legacyCoins = "coins"
        case completedSessionCount
        case totalFocusedSeconds
        case activeSession
        case ownedPlanets
        case focusPlanet
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try values.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        asteroids = try values.decodeIfPresent(Int.self, forKey: .asteroids)
            ?? values.decodeIfPresent(Int.self, forKey: .legacyCoins)
            ?? 0
        completedSessionCount = try values.decodeIfPresent(Int.self, forKey: .completedSessionCount) ?? 0
        totalFocusedSeconds = try values.decodeIfPresent(TimeInterval.self, forKey: .totalFocusedSeconds) ?? 0
        activeSession = try values.decodeIfPresent(FocusSession.self, forKey: .activeSession)
        ownedPlanets = []
        focusPlanet = Self.starterPlanet
        normalize(
            ownedPlanets: try values.decodeIfPresent([OwnedPlanet].self, forKey: .ownedPlanets) ?? [],
            focusPlanet: try values.decodeIfPresent(PlanetID.self, forKey: .focusPlanet) ?? Self.starterPlanet,
            createdAt: Date()
        )
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(schemaVersion, forKey: .schemaVersion)
        try values.encode(asteroids, forKey: .asteroids)
        try values.encode(completedSessionCount, forKey: .completedSessionCount)
        try values.encode(totalFocusedSeconds, forKey: .totalFocusedSeconds)
        try values.encodeIfPresent(activeSession, forKey: .activeSession)
        try values.encode(ownedPlanets, forKey: .ownedPlanets)
        try values.encode(focusPlanet, forKey: .focusPlanet)
    }
}

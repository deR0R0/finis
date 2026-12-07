import Foundation

public struct PlanetID: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public extension PlanetID {
    static let mercury = PlanetID(rawValue: "mercury")
    static let venus = PlanetID(rawValue: "venus")
    static let earth = PlanetID(rawValue: "earth")
    static let moon = PlanetID(rawValue: "moon")
    static let mars = PlanetID(rawValue: "mars")
    static let vesta = PlanetID(rawValue: "vesta")
    static let ceres = PlanetID(rawValue: "ceres")
    static let jupiter = PlanetID(rawValue: "jupiter")
    static let io = PlanetID(rawValue: "io")
    static let europa = PlanetID(rawValue: "europa")
    static let ganymede = PlanetID(rawValue: "ganymede")
    static let callisto = PlanetID(rawValue: "callisto")
    static let saturn = PlanetID(rawValue: "saturn")
    static let enceladus = PlanetID(rawValue: "enceladus")
    static let titan = PlanetID(rawValue: "titan")
    static let uranus = PlanetID(rawValue: "uranus")
    static let neptune = PlanetID(rawValue: "neptune")
    static let triton = PlanetID(rawValue: "triton")
    static let pluto = PlanetID(rawValue: "pluto")
    static let charon = PlanetID(rawValue: "charon")
    static let kepler22b = PlanetID(rawValue: "kepler-22b")
    static let trappist1e = PlanetID(rawValue: "trappist-1e")
    static let cancri55e = PlanetID(rawValue: "55-cancri-e")
    static let kepler186f = PlanetID(rawValue: "kepler-186f")
    static let kepler452b = PlanetID(rawValue: "kepler-452b")
}

public enum PlanetKind: String, Codable, Sendable, CaseIterable {
    case planet
    case dwarfPlanet
    case asteroid
    case moon
    case exoplanet
}

public enum PlanetRarity: Int, Codable, Sendable, CaseIterable, Comparable {
    case common
    case rare
    case epic
    case legendary

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public enum PlanetImagery: String, Codable, Sendable {
    case photographic
    case artistConcept
}

public struct Planet: Identifiable, Hashable, Sendable {
    public let id: PlanetID
    public let name: String
    public let kind: PlanetKind
    public let rarity: PlanetRarity
    public let imagery: PlanetImagery
    public let summary: String
    public let parent: String?

    public init(
        id: PlanetID,
        name: String,
        kind: PlanetKind,
        rarity: PlanetRarity,
        imagery: PlanetImagery? = nil,
        summary: String,
        parent: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.rarity = rarity
        self.imagery = imagery ?? (kind == .exoplanet ? .artistConcept : .photographic)
        self.summary = summary
        self.parent = parent
    }
}

/// Every collectible planet, in display order (outward from the Sun, then exoplanets by distance).
/// Each planet comes in every `PlanetVariant`; see `CollectibleID` for ownership rules.
public enum PlanetCatalog {
    public static let all: [Planet] = [
        Planet(id: .mercury, name: "Mercury", kind: .planet, rarity: .common, summary: "Smallest planet, closest to the Sun"),
        Planet(id: .venus, name: "Venus", kind: .planet, rarity: .epic, summary: "Hottest planet, veiled in sulfuric clouds"),
        Planet(id: .earth, name: "Earth", kind: .planet, rarity: .epic, summary: "Ocean world and the only known home of life"),
        Planet(id: .moon, name: "Moon", kind: .moon, rarity: .common, summary: "Earth's only natural satellite", parent: "Earth"),
        Planet(id: .mars, name: "Mars", kind: .planet, rarity: .epic, summary: "Dusty red planet with the tallest volcano"),
        Planet(id: .vesta, name: "Vesta", kind: .asteroid, rarity: .common, summary: "Second-largest body in the asteroid belt"),
        Planet(id: .ceres, name: "Ceres", kind: .dwarfPlanet, rarity: .common, summary: "Largest object in the asteroid belt"),
        Planet(id: .jupiter, name: "Jupiter", kind: .planet, rarity: .epic, summary: "Largest planet, home of the Great Red Spot"),
        Planet(id: .io, name: "Io", kind: .moon, rarity: .rare, summary: "Most volcanically active world known", parent: "Jupiter"),
        Planet(id: .europa, name: "Europa", kind: .moon, rarity: .rare, summary: "Icy shell over a global ocean", parent: "Jupiter"),
        Planet(id: .ganymede, name: "Ganymede", kind: .moon, rarity: .common, summary: "Largest moon in the Solar System", parent: "Jupiter"),
        Planet(id: .callisto, name: "Callisto", kind: .moon, rarity: .common, summary: "Most heavily cratered world known", parent: "Jupiter"),
        Planet(id: .saturn, name: "Saturn", kind: .planet, rarity: .epic, summary: "Gas giant with the brightest rings"),
        Planet(id: .enceladus, name: "Enceladus", kind: .moon, rarity: .rare, summary: "Icy moon venting geysers of water", parent: "Saturn"),
        Planet(id: .titan, name: "Titan", kind: .moon, rarity: .rare, summary: "Hazy moon with methane lakes", parent: "Saturn"),
        Planet(id: .uranus, name: "Uranus", kind: .planet, rarity: .rare, summary: "Ice giant rolling on its side"),
        Planet(id: .neptune, name: "Neptune", kind: .planet, rarity: .epic, summary: "Windiest planet, farthest from the Sun"),
        Planet(id: .triton, name: "Triton", kind: .moon, rarity: .rare, summary: "Retrograde moon, likely a captured dwarf planet", parent: "Neptune"),
        Planet(id: .pluto, name: "Pluto", kind: .dwarfPlanet, rarity: .rare, summary: "Dwarf planet with a heart-shaped glacier"),
        Planet(id: .charon, name: "Charon", kind: .moon, rarity: .common, summary: "Pluto's largest moon, half its size", parent: "Pluto"),
        Planet(id: .kepler22b, name: "Kepler-22b", kind: .exoplanet, rarity: .legendary, summary: "First Kepler planet found in a Sun-like star's habitable zone"),
        Planet(id: .trappist1e, name: "TRAPPIST-1e", kind: .exoplanet, rarity: .legendary, summary: "Rocky world in a red dwarf's habitable zone"),
        Planet(id: .cancri55e, name: "55 Cancri e", kind: .exoplanet, rarity: .legendary, summary: "Scorching super-Earth with a thick atmosphere"),
        Planet(id: .kepler186f, name: "Kepler-186f", kind: .exoplanet, rarity: .legendary, summary: "First Earth-size planet found in a habitable zone"),
        Planet(id: .kepler452b, name: "Kepler-452b", kind: .exoplanet, rarity: .legendary, summary: "Super-Earth orbiting a Sun-like star")
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func planet(_ id: PlanetID) -> Planet? {
        byID[id]
    }
}

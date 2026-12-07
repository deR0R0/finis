import Foundation

/// A cosmetic edition of a planet. Each planet + variant pair is its own collectible.
public enum PlanetVariant: String, Codable, Sendable, CaseIterable {
    case standard
    case aurora
    case frost
    case eclipse
    case infrared
    case golden

    public var displayName: String {
        switch self {
        case .standard: "Standard"
        case .aurora: "Aurora"
        case .frost: "Frost"
        case .eclipse: "Eclipse"
        case .infrared: "Infrared"
        case .golden: "Golden"
        }
    }

    /// Relative chance of this variant when a chest drops a planet.
    public var dropWeight: Int {
        switch self {
        case .standard: 60
        case .aurora: 14
        case .frost: 10
        case .eclipse: 8
        case .infrared: 6
        case .golden: 2
        }
    }

    /// Asteroid multiplier contributed by the variant; combined multiplicatively with rarity.
    public var multiplier: Double {
        switch self {
        case .standard: 1.0
        case .aurora: 1.1
        case .frost: 1.15
        case .eclipse: 1.2
        case .infrared: 1.25
        case .golden: 1.5
        }
    }
}

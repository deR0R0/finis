import FinisCore
import SwiftUI

extension Planet {
    var kindDescription: String {
        switch kind {
        case .planet: "Planet"
        case .dwarfPlanet: "Dwarf planet"
        case .asteroid: "Asteroid"
        case .moon: parent.map { "Moon of \($0)" } ?? "Moon"
        case .exoplanet: "Exoplanet"
        }
    }
}

extension PlanetRarity {
    var title: String {
        switch self {
        case .common: "Common"
        case .rare: "Rare"
        case .epic: "Epic"
        case .legendary: "Legendary"
        }
    }

    var color: Color {
        switch self {
        case .common: Theme.Rarity.common
        case .rare: Theme.Rarity.rare
        case .epic: Theme.Rarity.epic
        case .legendary: Theme.Rarity.legendary
        }
    }
}

/// The small uppercase rarity tag used on cards and in the reveal.
struct RarityLabel: View {
    let rarity: PlanetRarity

    var body: some View {
        Text(rarity.title.uppercased())
            .font(Theme.Typography.sectionLabel)
            .tracking(Theme.Typography.labelTracking)
            .foregroundStyle(rarity.color)
    }
}

extension CollectibleID {
    var planetInfo: Planet? { PlanetCatalog.planet(planet) }

    /// "Mars" for the standard variant, "Golden Mars" otherwise.
    var displayName: String {
        let name = planetInfo?.name ?? "Uncharted world"
        return variant == .standard ? name : "\(variant.displayName) \(name)"
    }

    var multiplierText: String { MultiplierFormat.text(multiplier) }
}

extension OwnedCollectible {
    /// "11 uses left", "1 use left", or "Unlimited uses" for the starter.
    var usesText: String {
        guard let usesRemaining else { return "Unlimited uses" }
        return usesRemaining == 1 ? "1 use left" : "\(usesRemaining) uses left"
    }

    /// "11 uses", "1 use", or "∞ uses".
    var usesShortText: String {
        guard let usesRemaining else { return "∞ uses" }
        return usesRemaining == 1 ? "1 use" : "\(usesRemaining) uses"
    }
}

enum MultiplierFormat {
    /// `1.5×`, `2×`, `1.44×`.
    static func text(_ multiplier: Double) -> String {
        "\(multiplier.formatted(.number.precision(.fractionLength(0...2))))×"
    }
}

/// A capsule naming a non-standard variant in its accent color.
struct VariantBadge: View {
    let variant: PlanetVariant

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: variant.symbolName)
                .font(.system(size: 9, weight: .semibold))
            Text(variant.displayName.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.8)
        }
        .foregroundStyle(variant.accentColor)
        .padding(.horizontal, 7)
        .frame(height: 18)
        .background(variant.accentColor.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(variant.accentColor.opacity(0.3), lineWidth: Theme.Layout.hairlineWidth))
        .accessibilityLabel("\(variant.displayName) variant")
    }
}

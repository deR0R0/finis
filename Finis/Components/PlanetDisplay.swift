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

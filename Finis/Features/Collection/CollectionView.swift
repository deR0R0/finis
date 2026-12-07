import FinisCore
import SwiftUI

struct CollectionView: View {
    @State private var showsCredits = false

    private let columns = [GridItem(.adaptive(minimum: 156), spacing: Theme.Spacing.medium)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.large) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                    Text("Collection")
                        .font(Theme.Typography.pageTitle)
                        .tracking(Theme.Typography.headingTracking)
                    Text("\(PlanetCatalog.all.count) worlds, each yours only once.")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.secondaryText)
                }
                LazyVGrid(columns: columns, spacing: Theme.Spacing.medium) {
                    ForEach(PlanetCatalog.all) { planet in
                        PlanetCard(planet: planet)
                    }
                }
                Button("Image credits") { showsCredits = true }
                    .buttonStyle(.ghost)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Theme.Spacing.xLarge)
            .padding(.top, Theme.Layout.titleBarInset + Theme.Spacing.small)
            .padding(.bottom, Theme.Spacing.large)
        }
        .scrollIndicators(.never)
        .sheet(isPresented: $showsCredits) {
            PlanetCreditsView()
        }
    }
}

private struct PlanetCard: View {
    let planet: Planet

    @State private var isVisible = false

    var body: some View {
        VStack(spacing: Theme.Spacing.xSmall) {
            PlanetVisualizer(planetID: planet.id, isAnimating: isVisible)
                .frame(width: 120, height: 120)
                .padding(.bottom, Theme.Spacing.small)
            Text(planet.name)
                .font(Theme.Typography.bodyMedium)
            Text(planet.kindDescription)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.secondaryText)
            Text(planet.rarity.title.uppercased())
                .font(Theme.Typography.sectionLabel)
                .tracking(Theme.Typography.labelTracking)
                .foregroundStyle(planet.rarity.color)
                .padding(.top, Theme.Spacing.xSmall)
            if planet.imagery == .artistConcept {
                Text("Artist's concept")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
            }
        }
        .lineLimit(1)
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, minHeight: 236, alignment: .top)
        .background(Theme.Palette.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .hairlineBorder(cornerRadius: Theme.Radius.large)
        .help(planet.summary)
        .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(planet.name), \(planet.kindDescription), \(planet.rarity.title)")
        .accessibilityHint(planet.summary)
    }
}

private extension Planet {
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

private extension PlanetRarity {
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

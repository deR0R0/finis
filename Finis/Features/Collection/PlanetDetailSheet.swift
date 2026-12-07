import FinisCore
import SwiftUI

/// Every variant of one planet: owned ones live with their multiplier and uses, the rest as
/// silhouettes.
struct PlanetDetailSheet: View {
    let planet: Planet

    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: Theme.Spacing.medium), GridItem(.flexible(), spacing: Theme.Spacing.medium), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                    RarityLabel(rarity: planet.rarity)
                    Text(planet.name)
                        .font(Theme.Typography.title)
                        .tracking(Theme.Typography.headingTracking)
                    Text(planet.imagery == .artistConcept ? "\(planet.kindDescription) · \(planet.summary) · Artist's concept" : "\(planet.kindDescription) · \(planet.summary)")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.secondary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Theme.Spacing.large)
            Hairline()
            LazyVGrid(columns: columns, spacing: Theme.Spacing.medium) {
                ForEach(PlanetVariant.allCases, id: \.self) { variant in
                    VariantTile(collectible: CollectibleID(planet: planet.id, variant: variant))
                }
            }
            .padding(Theme.Spacing.large)
        }
        .frame(width: 560)
        .background(Theme.Palette.background)
        .foregroundStyle(Theme.Palette.primaryText)
        .tint(Theme.Palette.accent)
        .preferredColorScheme(.dark)
    }
}

private struct VariantTile: View {
    let collectible: CollectibleID

    @Environment(PlayerModel.self) private var playerModel

    private var owned: OwnedCollectible? { playerModel.profile.owned(collectible) }
    private var isFocus: Bool { playerModel.profile.focus == collectible }
    private var variant: PlanetVariant { collectible.variant }

    var body: some View {
        VStack(spacing: Theme.Spacing.small) {
            Group {
                if owned != nil {
                    PlanetVisualizer(planetID: collectible.planet, variant: variant)
                } else {
                    LockedPlanetSilhouette(symbol: variant.symbolName)
                }
            }
            .frame(width: 92, height: 92)
            .padding(.top, Theme.Spacing.xSmall)
            HStack(spacing: 4) {
                if variant != .standard {
                    Image(systemName: variant.symbolName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(owned != nil ? variant.accentColor : Theme.Palette.tertiaryText)
                }
                Text(variant.displayName)
                    .font(Theme.Typography.bodyMedium)
                    .foregroundStyle(owned != nil ? Theme.Palette.primaryText : Theme.Palette.tertiaryText)
            }
            if let owned {
                HStack(spacing: Theme.Spacing.small) {
                    Text(collectible.multiplierText)
                    Text("·").foregroundStyle(Theme.Palette.tertiaryText)
                    Text(owned.usesShortText)
                }
                .font(Theme.Typography.mono)
                .foregroundStyle(owned.isLastUse ? Theme.Palette.asteroid : Theme.Palette.secondaryText)
                if isFocus {
                    Label("Focus", systemImage: "scope")
                        .font(Theme.Typography.caption.weight(.medium))
                        .foregroundStyle(Theme.Palette.accent)
                        .frame(height: 38)
                } else {
                    Button("Set as focus") { playerModel.setFocus(collectible) }
                        .buttonStyle(.secondary)
                }
            } else {
                Text("\(collectible.multiplierText) · Not owned")
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.Palette.tertiaryText)
                Color.clear.frame(height: 38)
            }
        }
        .lineLimit(1)
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity)
        .background(Theme.Palette.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .hairlineBorder(isFocus ? Theme.Palette.accent.opacity(0.4) : Theme.Palette.hairline, cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .combine)
    }
}

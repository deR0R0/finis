import FinisCore
import SwiftUI

/// The won planet, presented large with a rarity ring. When `animatesIn`, the ring draws
/// itself while the planet springs up and the details rise in after it.
struct RevealOverlay: View {
    let reveal: ChestReveal
    let done: () -> Void

    @Environment(PlayerModel.self) private var playerModel
    @State private var hasAppeared: Bool

    init(reveal: ChestReveal, animatesIn: Bool, done: @escaping () -> Void) {
        self.reveal = reveal
        self.done = done
        _hasAppeared = State(initialValue: !animatesIn)
    }

    private var planet: Planet? { PlanetCatalog.planet(reveal.planet) }
    private var rarityColor: Color { planet?.rarity.color ?? reveal.tier.color }
    private var isFocusPlanet: Bool { playerModel.profile.focusPlanet == reveal.planet }

    var body: some View {
        ZStack {
            Theme.Palette.background.opacity(0.9)
                .contentShape(Rectangle())
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .strokeBorder(rarityColor.opacity(0.14), lineWidth: Theme.Layout.hairlineWidth)
                        .frame(width: 300, height: 300)
                        .scaleEffect(hasAppeared ? 1 : 0.8)
                    Circle()
                        .trim(from: 0, to: hasAppeared ? 1 : 0)
                        .stroke(rarityColor, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 252, height: 252)
                        .shadow(color: rarityColor.opacity(0.35), radius: 8)
                    PlanetVisualizer(planetID: reveal.planet)
                        .frame(width: 236, height: 236)
                        .scaleEffect(hasAppeared ? 1 : 0.55)
                        .opacity(hasAppeared ? 1 : 0)
                }
                .frame(height: 300)
                details
                    .padding(.top, Theme.Spacing.large)
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(y: hasAppeared ? 0 : 12)
                    .animation(.smooth(duration: 0.6).delay(0.35), value: hasAppeared)
            }
            .padding(Theme.Spacing.xLarge)
        }
        .foregroundStyle(Theme.Palette.primaryText)
        .onAppear {
            withAnimation(.spring(duration: 0.9, bounce: 0.25)) { hasAppeared = true }
        }
    }

    private var details: some View {
        VStack(spacing: Theme.Spacing.small) {
            if let planet {
                RarityLabel(rarity: planet.rarity)
                Text(planet.name)
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(Theme.Typography.headingTracking)
                Text("\(planet.kindDescription) · \(planet.summary)")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .multilineTextAlignment(.center)
            }
            Label("Added to your collection", systemImage: "checkmark")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
                .labelStyle(.titleAndIcon)
            HStack(spacing: Theme.Spacing.small) {
                Button {
                    playerModel.setFocusPlanet(reveal.planet)
                } label: {
                    Label(isFocusPlanet ? "Focus planet" : "Set as focus planet", systemImage: isFocusPlanet ? "checkmark" : "scope")
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)
                .disabled(isFocusPlanet)
                Button(action: done) {
                    Text("Done")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .keyboardShortcut(.return, modifiers: [])
            }
            .frame(maxWidth: 420)
            .padding(.top, Theme.Spacing.medium)
        }
        .accessibilityElement(children: .contain)
    }
}

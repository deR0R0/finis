import FinisCore
import SwiftUI

struct CollectionView: View {
    @Environment(PlayerModel.self) private var playerModel
    @State private var showsCredits = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.large) {
                CollectionHeader()
                CollectionGrid()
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
        .alert("Something went wrong", isPresented: errorAlertIsPresented) {
            Button("OK", action: playerModel.dismissError)
        } message: {
            Text(playerModel.errorMessage ?? "Please try again.")
        }
    }

    private var errorAlertIsPresented: Binding<Bool> {
        Binding(
            get: { playerModel.errorMessage != nil },
            set: { if !$0 { playerModel.dismissError() } }
        )
    }
}

struct CollectionHeader: View {
    @Environment(PlayerModel.self) private var playerModel

    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                Text("Collection")
                    .font(Theme.Typography.pageTitle)
                    .tracking(Theme.Typography.headingTracking)
                Text("\(PlanetCatalog.all.count) worlds, each yours only once.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.secondaryText)
            }
            Spacer()
            Text("\(playerModel.collectedCount) / \(PlanetCatalog.all.count) collected")
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.Palette.secondaryText)
                .contentTransition(.numericText())
        }
    }
}

struct CollectionGrid: View {
    @Environment(PlayerModel.self) private var playerModel
    @State private var selection: PlanetID?

    private let columns = [GridItem(.adaptive(minimum: 156), spacing: Theme.Spacing.medium)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.Spacing.medium) {
            ForEach(PlanetCatalog.all) { planet in
                if playerModel.profile.owns(planet.id) {
                    Button {
                        selection = planet.id
                    } label: {
                        PlanetCard(planet: planet, isFocus: playerModel.profile.focusPlanet == planet.id)
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: isSelected(planet.id), arrowEdge: .bottom) {
                        FocusPlanetPopover(planet: planet) { selection = nil }
                    }
                } else {
                    LockedPlanetCard(planet: planet)
                }
            }
        }
    }

    private func isSelected(_ id: PlanetID) -> Binding<Bool> {
        Binding(
            get: { selection == id },
            set: { if !$0 { selection = nil } }
        )
    }
}

private struct PlanetCard: View {
    let planet: Planet
    let isFocus: Bool

    @State private var isVisible = false
    @State private var isHovered = false

    var body: some View {
        CardLayout(planet: planet, isHovered: isHovered) {
            PlanetVisualizer(planetID: planet.id, isAnimating: isVisible)
        }
        .overlay(alignment: .topTrailing) {
            if isFocus {
                FocusBadge()
                    .padding(Theme.Spacing.small)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: isFocus)
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .help(planet.summary)
        .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(planet.name), \(planet.kindDescription), \(planet.rarity.title)\(isFocus ? ", focus planet" : "")")
        .accessibilityHint(planet.summary)
    }
}

private struct LockedPlanetCard: View {
    let planet: Planet

    var body: some View {
        CardLayout(planet: planet, isLocked: true) {
            LockedPlanetSilhouette()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(planet.name), locked, \(planet.rarity.title)")
    }
}

private struct CardLayout<Artwork: View>: View {
    let planet: Planet
    var isLocked = false
    var isHovered = false
    @ViewBuilder var artwork: Artwork

    var body: some View {
        VStack(spacing: Theme.Spacing.xSmall) {
            artwork
                .frame(width: 120, height: 120)
                .padding(.bottom, Theme.Spacing.small)
            Text(planet.name)
                .font(Theme.Typography.bodyMedium)
                .foregroundStyle(isLocked ? Theme.Palette.tertiaryText : Theme.Palette.primaryText)
            Text(isLocked ? "Undiscovered" : planet.kindDescription)
                .font(Theme.Typography.caption)
                .foregroundStyle(isLocked ? Theme.Palette.tertiaryText : Theme.Palette.secondaryText)
            RarityLabel(rarity: planet.rarity)
                .opacity(isLocked ? 0.7 : 1)
                .padding(.top, Theme.Spacing.xSmall)
            if planet.imagery == .artistConcept, !isLocked {
                Text("Artist's concept")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
            }
        }
        .lineLimit(1)
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, minHeight: 236, alignment: .top)
        .background(
            isHovered ? Theme.Palette.hoverFill : Theme.Palette.fill,
            in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
        )
        .hairlineBorder(isHovered ? Theme.Palette.strongHairline : Theme.Palette.hairline, cornerRadius: Theme.Radius.large)
    }
}

/// A planet that hasn't been discovered: a dark, faintly lit disk with a lock.
struct LockedPlanetSilhouette: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.13), Color(white: 0.05), Color(white: 0.02)],
                        center: UnitPoint(x: 0.32, y: 0.3),
                        startRadius: 0,
                        endRadius: 90
                    )
                )
                .overlay(Circle().strokeBorder(Theme.Palette.strongHairline, lineWidth: Theme.Layout.hairlineWidth))
            Image(systemName: "lock.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
        .scaleEffect(1 / 1.06)
    }
}

private struct FocusBadge: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "scope")
                .font(.system(size: 9, weight: .semibold))
            Text("FOCUS")
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.8)
        }
        .foregroundStyle(Theme.Palette.accent)
        .padding(.horizontal, 6)
        .frame(height: 18)
        .background(Theme.Palette.accent.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.Palette.accent.opacity(0.3), lineWidth: Theme.Layout.hairlineWidth))
    }
}

private struct FocusPlanetPopover: View {
    let planet: Planet
    let dismiss: () -> Void

    @Environment(PlayerModel.self) private var playerModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                Text(planet.name)
                    .font(Theme.Typography.title)
                    .tracking(Theme.Typography.headingTracking)
                Text(planet.summary)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if playerModel.profile.focusPlanet == planet.id {
                Label("Your focus planet", systemImage: "scope")
                    .font(Theme.Typography.bodyMedium)
                    .foregroundStyle(Theme.Palette.accent)
                    .frame(maxWidth: .infinity, minHeight: 38)
            } else {
                Button {
                    playerModel.setFocusPlanet(planet.id)
                    dismiss()
                } label: {
                    Label("Set as focus planet", systemImage: "scope")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
            }
        }
        .padding(Theme.Spacing.large)
        .frame(width: 240)
        .foregroundStyle(Theme.Palette.primaryText)
    }
}

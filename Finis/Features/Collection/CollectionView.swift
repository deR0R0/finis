import FinisCore
import SwiftUI

struct CollectionView: View {
    @Environment(PlayerModel.self) private var playerModel
    @State private var showsCredits = false
    @State private var selection: Planet?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.large) {
                CollectionHeader()
                CollectionGrid(selection: $selection)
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
        .sheet(item: $selection) { planet in
            PlanetDetailSheet(planet: planet)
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
                Text("Six variants per world, each good for a set number of sessions.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.secondaryText)
            }
            Spacer()
            Text("\(playerModel.discoveredPlanetCount) / \(PlanetCatalog.all.count) planets · \(playerModel.ownedCollectibleCount) / \(CollectibleID.all.count) collectibles")
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.Palette.secondaryText)
                .contentTransition(.numericText())
                .fixedSize()
        }
    }
}

/// How a planet appears in the collection.
enum PlanetCardState: Equatable {
    /// At least one variant is owned; `best` is the one shown.
    case owned(best: CollectibleID, variantCount: Int)
    /// Owned before, but every variant has been used up.
    case usedUp
    case undiscovered
    /// Undiscovered epic or legendary: name and kind stay hidden.
    case mystery

    init(planet: Planet, profile: PlayerProfile) {
        let owned = profile.ownedVariants(of: planet.id)
        if let best = owned.max(by: { $0.id.variant.multiplier < $1.id.variant.multiplier }) {
            self = .owned(best: best.id, variantCount: owned.count)
        } else if profile.hasDiscovered(planet.id) {
            self = .usedUp
        } else {
            self = planet.rarity >= .epic ? .mystery : .undiscovered
        }
    }
}

struct CollectionGrid: View {
    @Binding var selection: Planet?

    @Environment(PlayerModel.self) private var playerModel

    private let columns = [GridItem(.adaptive(minimum: 156), spacing: Theme.Spacing.medium)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.Spacing.medium) {
            ForEach(PlanetCatalog.all) { planet in
                let state = PlanetCardState(planet: planet, profile: playerModel.profile)
                if state == .mystery {
                    PlanetCard(planet: planet, state: state, isFocus: false)
                } else {
                    Button {
                        selection = planet
                    } label: {
                        PlanetCard(planet: planet, state: state, isFocus: playerModel.profile.focus.planet == planet.id)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct PlanetCard: View {
    let planet: Planet
    let state: PlanetCardState
    let isFocus: Bool

    @State private var isVisible = false
    @State private var isHovered = false

    private var isLocked: Bool {
        if case .owned = state { return false }
        return true
    }

    private var title: String {
        switch state {
        case let .owned(best, _): best.displayName
        case .usedUp, .undiscovered: planet.name
        case .mystery: "???"
        }
    }

    private var caption: String {
        switch state {
        case .owned: planet.kindDescription
        case .usedUp: "Used up"
        case .undiscovered: "Undiscovered"
        case .mystery: "Unknown world"
        }
    }

    private var silhouetteSymbol: String {
        switch state {
        case .usedUp: "hourglass.bottomhalf.filled"
        case .mystery: "questionmark"
        case .owned, .undiscovered: "lock.fill"
        }
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.xSmall) {
            artwork
                .frame(width: 120, height: 120)
                .padding(.bottom, Theme.Spacing.small)
            Text(title)
                .font(Theme.Typography.bodyMedium)
                .foregroundStyle(isLocked ? Theme.Palette.tertiaryText : Theme.Palette.primaryText)
            Text(caption)
                .font(Theme.Typography.caption)
                .foregroundStyle(isLocked ? Theme.Palette.tertiaryText : Theme.Palette.secondaryText)
            RarityLabel(rarity: planet.rarity)
                .opacity(isLocked ? 0.7 : 1)
                .padding(.top, Theme.Spacing.xSmall)
        }
        .lineLimit(1)
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, minHeight: 222, alignment: .top)
        .background(
            isHovered ? Theme.Palette.hoverFill : Theme.Palette.fill,
            in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
        )
        .hairlineBorder(isHovered ? Theme.Palette.strongHairline : Theme.Palette.hairline, cornerRadius: Theme.Radius.large)
        .overlay(alignment: .topLeading) {
            if case let .owned(_, count) = state, count > 1 {
                Text("×\(count) variants")
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .padding(Theme.Spacing.small + 2)
            }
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
        .onHover { isHovered = $0 && state != .mystery }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .help(state == .mystery ? "Not yet discovered" : planet.summary)
        .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(caption), \(planet.rarity.title)\(isFocus ? ", focus planet" : "")")
    }

    @ViewBuilder
    private var artwork: some View {
        if case let .owned(best, _) = state {
            PlanetVisualizer(planetID: planet.id, variant: best.variant, isAnimating: isVisible)
        } else {
            LockedPlanetSilhouette(symbol: silhouetteSymbol)
        }
    }
}

/// A planet or variant that isn't owned: a dark, faintly lit disk with a symbol.
struct LockedPlanetSilhouette: View {
    var symbol = "lock.fill"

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
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
        .scaleEffect(1 / 1.06)
    }
}

struct FocusBadge: View {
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

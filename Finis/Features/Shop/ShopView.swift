import FinisCore
import SwiftUI

struct ChestReveal: Equatable {
    let planet: PlanetID
    let tier: ChestTier
}

struct ShopView: View {
    @Environment(ShopViewModel.self) private var viewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chargingTier: ChestTier?
    @State private var reveal: ChestReveal?
    @State private var flash: (color: Color, opacity: Double) = (.white, 0)

    var body: some View {
        ScrollView {
            ShopContent(chargingTier: chargingTier, isBusy: chargingTier != nil || reveal != nil, open: open)
                .padding(.horizontal, Theme.Spacing.xLarge)
                .padding(.top, Theme.Layout.titleBarInset + Theme.Spacing.small)
                .padding(.bottom, Theme.Spacing.large)
        }
        .scrollIndicators(.never)
        .overlay {
            if let reveal {
                RevealOverlay(reveal: reveal, animatesIn: !reduceMotion) {
                    withAnimation(.easeOut(duration: 0.3)) { self.reveal = nil }
                }
                .transition(.opacity)
            }
        }
        .overlay {
            flash.color
                .opacity(flash.opacity)
                .allowsHitTesting(false)
        }
        .alert("Couldn’t open the chest", isPresented: errorAlertIsPresented) {
            Button("OK", action: viewModel.dismissError)
        } message: {
            Text(viewModel.errorMessage ?? "Please try again.")
        }
    }

    /// Opening: the chest shakes and glows, a flash in its color, then the planet reveal.
    private func open(_ tier: ChestTier) {
        guard let planet = viewModel.open(tier) else { return }
        let won = ChestReveal(planet: planet, tier: tier)
        guard !reduceMotion else {
            withAnimation(.easeInOut(duration: 0.4)) { reveal = won }
            return
        }
        chargingTier = tier
        Task {
            try? await Task.sleep(for: .milliseconds(1_150))
            flash.color = tier.color.mix(with: .white, by: 0.55)
            withAnimation(.easeIn(duration: 0.16)) {
                flash.opacity = 0.85
            } completion: {
                chargingTier = nil
                reveal = won
                withAnimation(.easeOut(duration: 0.7)) { flash.opacity = 0 }
            }
        }
    }

    private var errorAlertIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.dismissError() } }
        )
    }
}

struct ShopContent: View {
    let chargingTier: ChestTier?
    let isBusy: Bool
    let open: (ChestTier) -> Void

    @Environment(PlayerModel.self) private var playerModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.large) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                Text("Shop")
                    .font(Theme.Typography.pageTitle)
                    .tracking(Theme.Typography.headingTracking)
                Text("Spend asteroids on a chest to discover a world you don’t own yet.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.secondaryText)
            }
            if playerModel.profile.isCollectionComplete {
                CollectionCompleteBanner()
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Theme.Spacing.medium) { cards }
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Theme.Spacing.medium) { cards }
            }
            Text("Chests never contain a world you already own. When a rarity is fully collected, its odds go to the rarities you still need.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cards: some View {
        ForEach(ChestTier.allCases) { tier in
            ChestCard(
                tier: tier,
                blocker: playerModel.profile.chestError(for: tier),
                shortfall: tier.cost - playerModel.profile.asteroids,
                isCharging: chargingTier == tier,
                isBusy: isBusy
            ) {
                open(tier)
            }
        }
    }
}

private struct ChestCard: View {
    let tier: ChestTier
    let blocker: ChestError?
    let shortfall: Int
    let isCharging: Bool
    let isBusy: Bool
    let open: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.medium) {
            ChestIllustration(tier: tier, isCharging: isCharging)
                .padding(.vertical, Theme.Spacing.small)
            VStack(spacing: 2) {
                Text(tier.name)
                    .font(Theme.Typography.title)
                    .tracking(Theme.Typography.headingTracking)
                Text(tier.tagline)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.secondaryText)
            }
            .lineLimit(1)
            AsteroidAmount(amount: tier.cost)
            ChestOdds(tier: tier)
            Spacer(minLength: 0)
            VStack(spacing: Theme.Spacing.xSmall + 2) {
                Button(action: open) {
                    Text("Open")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .disabled(blocker != nil || isBusy)
                Text(reason ?? " ")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
                    .contentTransition(.numericText())
            }
        }
        .padding(Theme.Spacing.large)
        .frame(minWidth: 190, maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .hairlineBorder(
            isCharging ? tier.color.opacity(0.6) : Theme.Palette.hairline,
            cornerRadius: Theme.Radius.large
        )
        .animation(.easeInOut(duration: 0.3), value: isCharging)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(tier.name), \(tier.cost) asteroids")
    }

    private var reason: String? {
        switch blocker {
        case .insufficientAsteroids: "Need \(shortfall.formatted()) more asteroids"
        case .collectionComplete: "Collection complete"
        case .saveFailed, nil: nil
        }
    }
}

private struct ChestOdds: View {
    let tier: ChestTier

    private var rarities: [(rarity: PlanetRarity, percent: Int)] {
        PlanetRarity.allCases.compactMap { rarity in
            let percent = tier.odds[rarity] ?? 0
            return percent > 0 ? (rarity, percent) : nil
        }
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.small) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    ForEach(rarities, id: \.rarity) { entry in
                        Capsule()
                            .fill(entry.rarity.color)
                            .frame(width: max(2, (proxy.size.width - CGFloat(rarities.count - 1) * 2) * Double(entry.percent) / 100))
                    }
                }
            }
            .frame(height: 4)
            VStack(spacing: 3) {
                ForEach(rarities, id: \.rarity) { entry in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(entry.rarity.color)
                            .frame(width: 6, height: 6)
                        Text(entry.rarity.title)
                            .foregroundStyle(Theme.Palette.secondaryText)
                        Spacer()
                        Text("\(entry.percent)%")
                            .font(Theme.Typography.mono)
                            .foregroundStyle(Theme.Palette.primaryText)
                    }
                    .font(Theme.Typography.caption)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rarities.map { "\($0.rarity.title) \($0.percent) percent" }.joined(separator: ", "))
    }
}

private struct CollectionCompleteBanner: View {
    var body: some View {
        HStack(spacing: Theme.Spacing.medium) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 16))
                .foregroundStyle(Theme.Rarity.legendary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Collection complete")
                    .font(Theme.Typography.bodyMedium)
                Text("You’ve discovered all \(PlanetCatalog.all.count) worlds. Nothing left to find, for now.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.medium)
        .background(Theme.Palette.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .hairlineBorder(Theme.Rarity.legendary.opacity(0.35), cornerRadius: Theme.Radius.large)
    }
}

import FinisCore
import SwiftUI

extension PlanetRarity {
    /// Chest pulses before the reveal: rarer finds build more tension.
    var revealPulseCount: Int {
        switch self {
        case .common: 2
        case .rare: 3
        case .epic: 4
        case .legendary: 5
        }
    }
}

/// Full-window chest opening: the chest pulses in its tier color, the last pulse in the won
/// rarity's color, then a flash gives way to the collectible. Click or Escape skips ahead.
struct RevealOverlay: View {
    let reveal: ChestReveal
    let done: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRevealed = false
    @State private var backdrop = 0.0
    @State private var chestIsIn = false
    @State private var pulse = 0
    @State private var flash = 0.0
    @State private var sequence: Task<Void, Never>?

    private var rarity: PlanetRarity { reveal.collectible.rarity ?? .common }
    private var pulseCount: Int { rarity.revealPulseCount }

    private func interval(afterPulse index: Int) -> Double {
        0.82 * pow(0.84, Double(index))
    }

    var body: some View {
        ZStack {
            Color.black.opacity(backdrop)
            if isRevealed {
                CollectibleReveal(reveal: reveal, animatesIn: !reduceMotion, done: done)
                    .transition(.opacity)
            } else {
                ChestBuildUp(
                    tier: reveal.tier,
                    pulse: pulse,
                    color: pulse >= pulseCount ? rarity.color : reveal.tier.color,
                    pulseDuration: interval(afterPulse: max(0, pulse - 1))
                )
                .scaleEffect(chestIsIn ? 1 : 0.7)
                .opacity(chestIsIn ? 1 : 0)
                .transition(.opacity)
            }
            rarity.color.mix(with: .white, by: 0.35)
                .opacity(flash)
                .allowsHitTesting(false)
            Button("Skip", action: skipOrDismiss)
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if !isRevealed { skipOrDismiss() }
        }
        .onAppear(perform: begin)
        .onDisappear { sequence?.cancel() }
    }

    private func begin() {
        guard !reduceMotion else {
            backdrop = 0.94
            isRevealed = true
            return
        }
        withAnimation(.easeOut(duration: 0.45)) { backdrop = 0.94 }
        withAnimation(.spring(duration: 0.6, bounce: 0.3)) { chestIsIn = true }
        sequence = Task {
            do {
                try await Task.sleep(for: .milliseconds(750))
                for index in 0..<pulseCount {
                    pulse = index + 1
                    try await Task.sleep(for: .seconds(interval(afterPulse: index)))
                }
                try await Task.sleep(for: .milliseconds(200))
                withAnimation(.easeIn(duration: 0.14)) { flash = 0.9 }
                try await Task.sleep(for: .milliseconds(140))
                isRevealed = true
                withAnimation(.easeOut(duration: 0.9)) { flash = 0 }
            } catch {}
        }
    }

    private func skipOrDismiss() {
        guard !isRevealed else { return done() }
        sequence?.cancel()
        withAnimation(.easeOut(duration: 0.25)) {
            backdrop = 0.94
            flash = 0
            isRevealed = true
        }
    }
}

struct PulseFrame {
    var scale = 1.0
    /// Shockwave progress, 0 at the pulse to 1 when fully expanded and faded.
    var ring = 1.0
    var glow = 0.0
}

/// The large chest, animating one pop, glow and shockwave each time `pulse` increments.
struct ChestBuildUp: View {
    let tier: ChestTier
    let pulse: Int
    let color: Color
    let pulseDuration: Double

    var body: some View {
        Color.clear
            .keyframeAnimator(initialValue: PulseFrame(), trigger: pulse) { _, frame in
                ChestPulseStage(tier: tier, color: color, frame: frame)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(1.09, duration: 0.08)
                    SpringKeyframe(1, duration: max(0.25, pulseDuration - 0.08), spring: .bouncy)
                }
                KeyframeTrack(\.ring) {
                    MoveKeyframe(0)
                    CubicKeyframe(1, duration: pulseDuration * 0.95)
                }
                KeyframeTrack(\.glow) {
                    CubicKeyframe(1, duration: 0.08)
                    CubicKeyframe(0.25, duration: max(0.2, pulseDuration - 0.08))
                }
            }
    }
}

struct ChestPulseStage: View {
    let tier: ChestTier
    let color: Color
    let frame: PulseFrame

    var body: some View {
        VStack(spacing: Theme.Spacing.xLarge) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 240, height: 240)
                    .blur(radius: 70)
                    .opacity(0.12 + 0.4 * frame.glow)
                Circle()
                    .strokeBorder(color, lineWidth: 1 + 2 * (1 - frame.ring))
                    .frame(width: 220, height: 220)
                    .scaleEffect(0.7 + 1.8 * frame.ring)
                    .opacity(0.85 * (1 - frame.ring))
                Circle()
                    .fill(color.opacity(0.18))
                    .frame(width: 220, height: 220)
                    .blur(radius: 18)
                    .scaleEffect(0.6 + 1.2 * frame.ring)
                    .opacity(1 - frame.ring)
                ChestIllustration(tier: tier)
                    .scaleEffect(2.3 * frame.scale)
                    .shadow(color: color.opacity(0.5 * frame.glow), radius: 24)
            }
            .frame(width: 320, height: 300)
            VStack(spacing: Theme.Spacing.xSmall) {
                Text(tier.name.uppercased())
                    .font(Theme.Typography.sectionLabel)
                    .tracking(Theme.Typography.labelTracking)
                    .foregroundStyle(Theme.Palette.secondaryText)
                Text("Click to skip")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Opening \(tier.name)")
    }
}

/// The won collectible: live planet, rarity ring, name, variant, multiplier and uses.
struct CollectibleReveal: View {
    let reveal: ChestReveal
    let done: () -> Void

    @Environment(PlayerModel.self) private var playerModel
    @State private var hasAppeared: Bool

    init(reveal: ChestReveal, animatesIn: Bool, done: @escaping () -> Void) {
        self.reveal = reveal
        self.done = done
        _hasAppeared = State(initialValue: !animatesIn)
    }

    private var collectible: CollectibleID { reveal.collectible }
    private var planet: Planet? { collectible.planetInfo }
    private var rarityColor: Color { collectible.rarity?.color ?? reveal.tier.color }
    private var isFocus: Bool { playerModel.profile.focus == collectible }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(rarityColor.opacity(0.1))
                    .frame(width: 300, height: 300)
                    .blur(radius: 50)
                Circle()
                    .strokeBorder(rarityColor.opacity(0.16), lineWidth: Theme.Layout.hairlineWidth)
                    .frame(width: 320, height: 320)
                    .scaleEffect(hasAppeared ? 1 : 0.8)
                Circle()
                    .trim(from: 0, to: hasAppeared ? 1 : 0)
                    .stroke(rarityColor, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 272, height: 272)
                    .shadow(color: rarityColor.opacity(0.4), radius: 10)
                PlanetVisualizer(planetID: collectible.planet, variant: collectible.variant)
                    .frame(width: 252, height: 252)
                    .scaleEffect(hasAppeared ? 1 : 0.55)
                    .opacity(hasAppeared ? 1 : 0)
            }
            .frame(height: 320)
            details
                .padding(.top, Theme.Spacing.large)
                .opacity(hasAppeared ? 1 : 0)
                .offset(y: hasAppeared ? 0 : 12)
                .animation(.smooth(duration: 0.6).delay(0.35), value: hasAppeared)
        }
        .padding(Theme.Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Theme.Palette.primaryText)
        .onAppear {
            withAnimation(.spring(duration: 0.9, bounce: 0.25)) { hasAppeared = true }
        }
    }

    private var details: some View {
        VStack(spacing: Theme.Spacing.small) {
            HStack(spacing: Theme.Spacing.small) {
                if let rarity = collectible.rarity {
                    RarityLabel(rarity: rarity)
                }
                if collectible.variant != .standard {
                    VariantBadge(variant: collectible.variant)
                }
            }
            Text(collectible.displayName)
                .font(.system(size: 30, weight: .semibold))
                .tracking(Theme.Typography.headingTracking)
            if let planet {
                Text("\(planet.kindDescription) · \(planet.summary)")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: Theme.Spacing.medium) {
                Label {
                    Text("\(collectible.multiplierText) asteroids")
                } icon: {
                    AsteroidIcon(size: 11)
                }
                Text("·").foregroundStyle(Theme.Palette.tertiaryText)
                Text(collectible.startingUses.map { "\($0) uses" } ?? "Unlimited uses")
            }
            .font(Theme.Typography.bodyMedium.monospacedDigit())
            .padding(.top, Theme.Spacing.xSmall)
            Label("Added to your collection", systemImage: "checkmark")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
            HStack(spacing: Theme.Spacing.small) {
                Button {
                    playerModel.setFocus(collectible)
                } label: {
                    Label(isFocus ? "Focus planet" : "Set as focus planet", systemImage: isFocus ? "checkmark" : "scope")
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)
                .disabled(isFocus || !playerModel.profile.owns(collectible))
                Button(action: done) {
                    Text("Done")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .keyboardShortcut(.defaultAction)
            }
            .frame(maxWidth: 420)
            .padding(.top, Theme.Spacing.medium)
        }
        .accessibilityElement(children: .contain)
    }
}

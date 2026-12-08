import FinisCore
import SwiftUI

struct FocusView: View {
    @Environment(FocusViewModel.self) private var viewModel
    @Environment(PlayerModel.self) private var playerModel
    @Environment(SettingsStore.self) private var settingsStore
    var body: some View {
        @Bindable var viewModel = viewModel
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            dial
                .frame(maxWidth: 380, maxHeight: 380)
            readout
                .padding(.top, -24)
            controls
                .frame(maxWidth: 280)
                .padding(.top, Theme.Spacing.xLarge)
            Spacer(minLength: 16)
        }
        .padding(Theme.Spacing.xLarge)
        .padding(.top, Theme.Layout.titleBarInset - Theme.Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.smooth(duration: 0.5), value: viewModel.phase)
        .giveUpConfirmation(isPresented: $viewModel.isConfirmingGiveUp, giveUp: viewModel.giveUp)
        .alert("Something went wrong", isPresented: errorAlertIsPresented) {
            Button("OK", action: dismissErrors)
        } message: {
            Text(viewModel.errorMessage ?? settingsStore.errorMessage ?? "Please try again.")
        }
    }

    private var isIdle: Bool {
        if case .idle = viewModel.phase { return true }
        return false
    }

    private var isRunning: Bool {
        if case .running = viewModel.phase { return true }
        return false
    }

    /// The focus collectible while idle; the session's own collectible afterwards, so a
    /// collectible used up by this session stays on screen until the result is dismissed.
    private var collectible: CollectibleID {
        switch viewModel.phase {
        case .idle: playerModel.profile.focus
        case let .running(session), let .abandoned(session): session.collectible ?? .starter
        case let .completed(outcome): outcome.collectible
        }
    }

    private var dialTint: Color {
        switch viewModel.phase {
        case .idle, .running, .completed: Theme.Palette.accent
        case .abandoned: Theme.Palette.tertiaryText
        }
    }

    private var dial: some View {
        ArcDial(
            fill: viewModel.dialFill,
            tint: dialTint,
            isInteractive: isIdle,
            onScrub: viewModel.setDurationFraction
        ) {
            PlanetVisualizer(planetID: collectible.planet, variant: collectible.variant)
                .scaleEffect(isIdle ? 0.94 : 1)
                .accessibilityLabel(collectible.displayName)
        }
        .animation(.smooth(duration: 0.7), value: viewModel.phase)
        .animation(isRunning ? .linear(duration: 0.25) : .interactiveSpring(duration: 0.25), value: viewModel.dialFill)
        .focusable(isIdle)
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .rightArrow, .downArrow, .leftArrow]) { press in
            guard isIdle else { return .ignored }
            let increases = press.key == .upArrow || press.key == .rightArrow
            viewModel.adjustDuration(bySteps: increases ? 1 : -1)
            return .handled
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Focus length")
        .accessibilityValue(DurationFormat.label(viewModel.selectedDuration))
        .accessibilityAdjustableAction { direction in
            guard isIdle else { return }
            switch direction {
            case .increment: viewModel.adjustDuration(bySteps: 1)
            case .decrement: viewModel.adjustDuration(bySteps: -1)
            @unknown default: break
            }
        }
    }

    private var readout: some View {
        VStack(spacing: Theme.Spacing.small) {
            HStack(spacing: 5) {
                if collectible.variant != .standard {
                    Image(systemName: collectible.variant.symbolName)
                        .foregroundStyle(collectible.variant.accentColor)
                }
                Text(collectible.displayName.uppercased())
            }
            .font(Theme.Typography.sectionLabel)
            .tracking(Theme.Typography.labelTracking)
            .foregroundStyle(Theme.Palette.secondaryText)
            .contentTransition(.opacity)
            Text(DurationFormat.clock(viewModel.remaining))
                .font(Theme.Typography.countdown)
                .tracking(-1)
                .foregroundStyle(Theme.Palette.primaryText)
                .contentTransition(.numericText(countsDown: isRunning))
                .animation(.snappy, value: Int(viewModel.remaining.rounded(.up)))
                .minimumScaleFactor(0.7)
                .accessibilityLabel("Time remaining \(DurationFormat.clock(viewModel.remaining))")
            statusText
                .font(Theme.Typography.body)
                .foregroundStyle(Theme.Palette.secondaryText)
                .contentTransition(.numericText())
                .animation(.snappy, value: viewModel.projectedAsteroids)
            if isIdle, playerModel.profile.focusCollectible.isLastUse {
                Label("Last use: \(collectible.displayName) will leave your collection after this session", systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.Typography.caption.weight(.medium))
                    .foregroundStyle(Theme.Palette.asteroid)
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
        }
    }

    private var statusText: Text {
        switch viewModel.phase {
        case .idle:
            idleHint
        case .running:
            Text("Stay present. Your planet is growing.")
        case .completed:
            Text("Beautifully done.")
        case .abandoned:
            Text("Every fresh start counts.")
        }
    }

    private var idleHint: Text {
        let focus = playerModel.profile.focusCollectible
        let earns = "Earns \(viewModel.projectedAsteroids) asteroids"
        guard focus.usesRemaining != nil else {
            return Text("\(earns) · drag the ring to adjust")
        }
        return Text("\(earns) · \(focus.id.multiplierText) · \(focus.usesText)")
    }

    @ViewBuilder
    private var controls: some View {
        ZStack {
            switch viewModel.phase {
            case .idle:
                VStack(spacing: Theme.Spacing.medium) {
                    Button(action: viewModel.start) {
                        Label("Start Focus", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.primary)
                    .keyboardShortcut(.return, modifiers: [])
                    DeepFocusChip(isRunning: false)
                }
                .transition(.blurReplace)
            case .running:
                VStack(spacing: Theme.Spacing.medium) {
                    Button {
                        viewModel.isConfirmingGiveUp = true
                    } label: {
                        Label("Give Up", systemImage: "xmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.secondary)
                    DeepFocusChip(isRunning: true)
                }
                .transition(.blurReplace)
            case let .completed(outcome):
                resultCard(
                    title: outcome.multiplier == 1
                        ? "+\(outcome.asteroidsEarned) asteroids"
                        : "+\(outcome.asteroidsEarned) asteroids (\(MultiplierFormat.text(outcome.multiplier)))",
                    note: outcome.collectibleRevoked ? "\(outcome.collectible.displayName) has been used up" : nil
                ) {
                    AsteroidIcon(size: 16)
                }
            case .abandoned:
                resultCard(title: "No asteroids this time", note: nil) {
                    Image(systemName: "moon.zzz")
                        .foregroundStyle(Theme.Palette.tertiaryText)
                }
            }
        }
    }

    private func resultCard(title: String, note: String?, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: Theme.Spacing.medium) {
            VStack(spacing: Theme.Spacing.xSmall) {
                HStack(spacing: Theme.Spacing.small) {
                    icon()
                    Text(title)
                        .tracking(Theme.Typography.headingTracking)
                }
                .font(Theme.Typography.title)
                if let note {
                    Text(note)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.secondaryText)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.vertical, Theme.Spacing.small)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.Palette.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
            .hairlineBorder(cornerRadius: Theme.Radius.large)
            Button(action: viewModel.dismissResult) {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .keyboardShortcut(.return, modifiers: [])
        }
        .transition(.blurReplace.combined(with: .scale(0.96)))
    }

    private var errorAlertIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil || settingsStore.errorMessage != nil },
            set: { if !$0 { dismissErrors() } }
        )
    }

    private func dismissErrors() {
        viewModel.dismissError()
        settingsStore.dismissError()
    }
}

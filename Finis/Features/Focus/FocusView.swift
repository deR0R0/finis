import FinisCore
import SwiftUI

struct FocusView: View {
    @Environment(FocusViewModel.self) private var viewModel
    @Environment(PlayerModel.self) private var playerModel
    @Environment(SettingsStore.self) private var settingsStore
    @State private var confirmsAbandon = false

    var body: some View {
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
        .confirmationDialog(
            "Give up this focus session?",
            isPresented: $confirmsAbandon,
            titleVisibility: .visible
        ) {
            Button("Give Up", role: .destructive, action: viewModel.giveUp)
            Button("Keep Focusing", role: .cancel) {}
        } message: {
            Text("Leaving now means this session earns no asteroids.")
        }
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
            PlanetVisualizer(planetID: playerModel.profile.focusPlanet)
                .scaleEffect(isIdle ? 0.94 : 1)
                .accessibilityLabel(PlanetCatalog.planet(playerModel.profile.focusPlanet)?.name ?? "Focus planet")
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
        }
    }

    private var statusText: Text {
        switch viewModel.phase {
        case .idle:
            Text("Earns \(viewModel.projectedAsteroids) asteroids · drag the ring to adjust")
        case .running:
            Text("Stay present. Your planet is growing.")
        case .completed:
            Text("Beautifully done.")
        case .abandoned:
            Text("Every fresh start counts.")
        }
    }

    @ViewBuilder
    private var controls: some View {
        ZStack {
            switch viewModel.phase {
            case .idle:
                Button(action: viewModel.start) {
                    Label("Start Focus", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .keyboardShortcut(.return, modifiers: [])
                .transition(.blurReplace)
            case .running:
                Button {
                    confirmsAbandon = true
                } label: {
                    Label("Give Up", systemImage: "xmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)
                .transition(.blurReplace)
            case let .completed(outcome):
                resultCard(title: "+\(outcome.asteroidsEarned) asteroids") {
                    AsteroidIcon(size: 16)
                }
            case .abandoned:
                resultCard(title: "No asteroids this time") {
                    Image(systemName: "moon.zzz")
                        .foregroundStyle(Theme.Palette.tertiaryText)
                }
            }
        }
    }

    private func resultCard(title: String, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: Theme.Spacing.medium) {
            HStack(spacing: Theme.Spacing.small) {
                icon()
                Text(title)
                    .tracking(Theme.Typography.headingTracking)
            }
            .font(Theme.Typography.title)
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

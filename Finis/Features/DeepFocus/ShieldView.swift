import FinisCore
import SwiftUI

/// Covers the screen while a blocked app tries to come forward during a focus session.
struct ShieldView: View {
    @Environment(AppGuard.self) private var appGuard
    @Environment(FocusViewModel.self) private var viewModel
    @Environment(SettingsStore.self) private var settingsStore
    @State private var confirmsAbandon = false

    private var collectible: CollectibleID {
        viewModel.runningSession?.collectible ?? .starter
    }

    var body: some View {
        VStack(spacing: 0) {
            PlanetVisualizer(planetID: collectible.planet, variant: collectible.variant)
                .frame(width: 220, height: 220)
                .accessibilityLabel(collectible.displayName)
            VStack(spacing: Theme.Spacing.small) {
                Text("DEEP FOCUS")
                    .font(Theme.Typography.sectionLabel)
                    .tracking(Theme.Typography.labelTracking)
                    .foregroundStyle(Theme.Palette.accent)
                Text("\(appGuard.blockedAppName) is blocked during your focus session")
                    .font(Theme.Typography.title)
                    .tracking(Theme.Typography.headingTracking)
                    .foregroundStyle(Theme.Palette.primaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, Theme.Spacing.xLarge)
            Text(DurationFormat.clock(viewModel.remaining))
                .font(Theme.Typography.countdown)
                .tracking(-1)
                .foregroundStyle(Theme.Palette.primaryText)
                .contentTransition(.numericText(countsDown: true))
                .animation(.snappy, value: Int(viewModel.remaining.rounded(.up)))
                .accessibilityLabel("Time remaining \(DurationFormat.clock(viewModel.remaining))")
                .padding(.top, Theme.Spacing.medium)
            VStack(spacing: Theme.Spacing.small) {
                Button(action: appGuard.returnToFocus) {
                    Label("Back to focus", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .keyboardShortcut(.return, modifiers: [])
                Button("Give up session") { confirmsAbandon = true }
                    .buttonStyle(.ghost)
            }
            .frame(width: 240)
            .padding(.top, Theme.Spacing.xLarge)
        }
        .padding(Theme.Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            StarfieldBackground(isTwinkling: settingsStore.settings.twinklingStars)
        }
        .preferredColorScheme(.dark)
        .giveUpConfirmation(isPresented: $confirmsAbandon, giveUp: viewModel.giveUp)
    }
}

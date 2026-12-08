import FinisCore
import SwiftUI

/// Covers one window of a blocked app during a focus session; scales to the window's size.
struct BlockedWindowOverlay: View {
    let appName: String
    let reveal: () -> Void
    let returnToFocus: () -> Void
    let giveUp: () -> Void

    @Environment(FocusViewModel.self) private var viewModel

    private var collectible: CollectibleID {
        viewModel.runningSession?.collectible ?? .starter
    }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let isCompact = side < 360
            VStack(spacing: isCompact ? Theme.Spacing.small : Theme.Spacing.medium) {
                if proxy.size.width >= 280, proxy.size.height >= 300 {
                    PlanetVisualizer(planetID: collectible.planet, variant: collectible.variant)
                        .frame(width: min(140, side * 0.28), height: min(140, side * 0.28))
                        .accessibilityLabel(collectible.displayName)
                        .padding(.bottom, Theme.Spacing.xSmall)
                }
                Text("\(appName) is blocked during your focus session")
                    .font(isCompact ? Theme.Typography.bodyMedium : Theme.Typography.title)
                    .tracking(Theme.Typography.headingTracking)
                    .foregroundStyle(Theme.Palette.primaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(DurationFormat.clock(viewModel.remaining))
                    .font(.system(size: min(48, max(22, side * 0.1)), weight: .thin).monospacedDigit())
                    .tracking(-0.5)
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: Int(viewModel.remaining.rounded(.up)))
                    .accessibilityLabel("Time remaining \(DurationFormat.clock(viewModel.remaining))")
                VStack(spacing: Theme.Spacing.xSmall) {
                    Button(action: returnToFocus) {
                        Label("Back to focus", systemImage: "arrow.uturn.backward")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.primary)
                    Button("Give up session", action: giveUp)
                        .buttonStyle(.ghost)
                }
                .frame(width: min(220, proxy.size.width - 2 * Theme.Spacing.medium))
                .padding(.top, isCompact ? 0 : Theme.Spacing.small)
            }
            .padding(Theme.Spacing.medium)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Rectangle())
            .onTapGesture(perform: reveal)
        }
        .background {
            StarfieldBackground(isTwinkling: false)
        }
        .preferredColorScheme(.dark)
    }
}

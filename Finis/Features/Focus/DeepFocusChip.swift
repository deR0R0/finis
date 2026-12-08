import FinisCore
import SwiftUI

/// Idle: toggles Deep Focus and summarizes the active list. Running: a quiet indicator with the same summary.
struct DeepFocusChip: View {
    let isRunning: Bool

    @Environment(SettingsStore.self) private var settingsStore
    @State private var isHovered = false

    private var deepFocus: DeepFocusSettings { settingsStore.settings.deepFocus }

    var body: some View {
        if isRunning {
            if deepFocus.isEnabled {
                Label(summary, systemImage: "shield.lefthalf.filled")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
            }
        } else {
            Button {
                settingsStore.updateDeepFocus { $0.isEnabled.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: deepFocus.isEnabled ? "shield.lefthalf.filled" : "shield.slash")
                        .foregroundStyle(deepFocus.isEnabled ? Theme.Palette.accent : Theme.Palette.tertiaryText)
                    Text(summary)
                        .foregroundStyle(deepFocus.isEnabled ? Theme.Palette.primaryText : Theme.Palette.secondaryText)
                }
                .font(Theme.Typography.caption.weight(.medium))
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(isHovered ? Theme.Palette.hoverFill : Theme.Palette.fill, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(isHovered ? Theme.Palette.hoverHairline : Theme.Palette.hairline, lineWidth: Theme.Layout.hairlineWidth)
                }
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .accessibilityLabel("Deep Focus")
            .accessibilityValue(summary)
            .accessibilityAddTraits(.isToggle)
        }
    }

    private var summary: String {
        guard deepFocus.isEnabled else { return "Deep Focus off" }
        let count = deepFocus.activeList.count
        let apps = count == 1 ? "1 app" : "\(count) apps"
        switch deepFocus.mode {
        case .blocklist: return "Deep Focus · blocking \(apps)"
        case .allowlist: return "Deep Focus · \(apps) allowed"
        }
    }
}

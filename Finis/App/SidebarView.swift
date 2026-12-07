import SwiftUI

struct SidebarView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(FocusViewModel.self) private var focusViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("FINIS")
                .font(Theme.Typography.wordmark)
                .tracking(Theme.Typography.wordmarkTracking)
                .foregroundStyle(Theme.Palette.primaryText)
                .padding(.horizontal, Theme.Spacing.medium - 2)
                .padding(.bottom, Theme.Spacing.large)
            VStack(spacing: 2) {
                ForEach(AppSection.allCases) { section in
                    SidebarRow(
                        section: section,
                        isSelected: navigation.selection == section,
                        detail: detail(for: section)
                    ) {
                        navigation.selection = section
                    }
                }
            }
            Spacer()
            CoinBalanceView(balance: focusViewModel.profile.coins)
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .padding(.top, Theme.Layout.titleBarInset + Theme.Spacing.small)
        .padding(.bottom, Theme.Spacing.medium)
        .frame(maxHeight: .infinity)
    }

    private func detail(for section: AppSection) -> String? {
        guard section == .focus, case .running = focusViewModel.phase else { return nil }
        return DurationFormat.clock(focusViewModel.remaining)
    }
}

private struct SidebarRow: View {
    let section: AppSection
    let isSelected: Bool
    let detail: String?
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.small + 2) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13))
                    .frame(width: 16)
                Text(section.title)
                    .font(Theme.Typography.bodyMedium)
                Spacer(minLength: Theme.Spacing.xSmall)
                if let detail {
                    Text(detail)
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.Palette.accent)
                        .contentTransition(.numericText(countsDown: true))
                        .transition(.opacity)
                }
            }
            .foregroundStyle(isSelected || isHovered ? Theme.Palette.primaryText : Theme.Palette.secondaryText)
            .padding(.horizontal, Theme.Spacing.medium - 2)
            .frame(height: 32)
            .background(background, in: shape)
            .hairlineBorder(isSelected ? Theme.Palette.hairline : .clear, cornerRadius: Theme.Radius.small)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .animation(.snappy, value: detail)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(detail.map { "\($0) remaining" } ?? "")
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
    }

    private var background: Color {
        isSelected ? Theme.Palette.hoverFill : isHovered ? Theme.Palette.fill : .clear
    }
}

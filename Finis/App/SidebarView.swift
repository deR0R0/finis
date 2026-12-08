import SwiftUI

struct SidebarView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(PlayerModel.self) private var playerModel
    @Namespace private var selection

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: Theme.Spacing.xSmall) {
                ForEach(AppSection.allCases) { section in
                    SidebarRow(
                        section: section,
                        isSelected: navigation.selection == section,
                        selection: selection
                    ) {
                        withAnimation(.smooth(duration: 0.3)) { navigation.select(section) }
                    }
                }
            }
            .padding(.leading, -Self.edgeInset)
            Spacer()
            AsteroidBalanceView(balance: playerModel.profile.asteroids)
        }
        .padding(.horizontal, Self.edgeInset)
        .padding(.top, Theme.Layout.titleBarInset - Theme.Layout.sidebarInset + Theme.Spacing.small)
        .padding(.bottom, Self.edgeInset)
        .frame(maxHeight: .infinity)
    }

    static let edgeInset = Theme.Spacing.small + 2
}

private struct SidebarRow: View {
    let section: AppSection
    let isSelected: Bool
    let selection: Namespace.ID
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.medium) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                    .frame(width: 20)
                Text(section.title)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                Spacer(minLength: Theme.Spacing.xSmall)
            }
            .foregroundStyle(isSelected || isHovered ? Theme.Palette.primaryText : Theme.Palette.secondaryText)
            .padding(.leading, SidebarView.edgeInset + Theme.Spacing.medium)
            .padding(.trailing, Theme.Spacing.medium)
            .frame(height: Self.height)
            .background {
                if isSelected {
                    Self.shape
                        .fill(Theme.Palette.accent.opacity(0.1))
                        .overlay { Self.shape.strokeBorder(Theme.Palette.accent.opacity(0.28), lineWidth: Theme.Layout.hairlineWidth) }
                        .overlay(alignment: .leading) {
                            UnevenRoundedRectangle(
                                cornerRadii: .init(bottomTrailing: 2, topTrailing: 2),
                                style: .continuous
                            )
                            .fill(Theme.Palette.accent)
                            .frame(width: 3, height: Self.height * 0.55)
                            .shadow(color: Theme.Palette.accent.opacity(0.8), radius: 6)
                        }
                        .matchedGeometryEffect(id: "selection", in: selection)
                } else if isHovered {
                    Self.shape.fill(Theme.Palette.fill)
                }
            }
            .contentShape(Self.shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private static let height: CGFloat = 44

    /// Square against the panel's leading edge, a semicircle on the trailing side.
    private static let shape = UnevenRoundedRectangle(
        cornerRadii: .init(bottomTrailing: height / 2, topTrailing: height / 2),
        style: .continuous
    )
}

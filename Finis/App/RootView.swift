import SwiftUI

struct RootView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .frame(width: Theme.Layout.sidebarWidth)
                .background(Theme.Palette.sidebar)
            Hairline(axis: .vertical)
            ZStack {
                detail(for: navigation.selection)
                    .id(navigation.selection)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .offset(y: 12)),
                            removal: .opacity
                        )
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.smooth(duration: 0.35), value: navigation.selection)
        }
        .foregroundStyle(Theme.Palette.primaryText)
        .tint(Theme.Palette.accent)
        .background {
            StarfieldBackground(isTwinkling: settingsStore.settings.twinklingStars)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func detail(for section: AppSection) -> some View {
        switch section {
        case .focus: FocusView()
        case .collection: CollectionView()
        case .calendar: CalendarView()
        case .settings: SettingsView()
        }
    }
}

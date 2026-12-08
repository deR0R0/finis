import SwiftUI

struct RootView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(SettingsStore.self) private var settingsStore
    @Environment(ShopViewModel.self) private var shopViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sidebarOverride: Bool?
    @State private var contentOpacity = 1.0

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .background(Theme.Palette.sidebar, in: sidebarShape)
                .hairlineBorder(cornerRadius: Theme.Radius.panel)
                .padding([.leading, .vertical], Theme.Layout.sidebarInset)
                .frame(width: Theme.Layout.sidebarWidth)
                .frame(width: showsSidebar ? Theme.Layout.sidebarWidth : 0, alignment: .trailing)
                .clipped()
                .opacity(showsSidebar ? 1 : 0)
                .allowsHitTesting(showsSidebar)
                .accessibilityHidden(!showsSidebar)
            ZStack {
                detail(for: navigation.visibleSection)
                    .id(navigation.visibleSection)
                    .transition(pageTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.smooth(duration: 0.35), value: navigation.visibleSection)
        }
        .opacity(contentOpacity)
        .foregroundStyle(Theme.Palette.primaryText)
        .tint(Theme.Palette.accent)
        .background {
            StarfieldBackground(isTwinkling: settingsStore.settings.twinklingStars)
        }
        .overlay {
            if let reveal = shopViewModel.reveal {
                RevealOverlay(reveal: reveal) {
                    withAnimation(.easeOut(duration: 0.3)) { shopViewModel.dismissReveal() }
                }
                .id(reveal.id)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: shopViewModel.reveal?.id)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onAppear { sidebarOverride = !navigation.isLocked }
        .onChange(of: navigation.isLocked) { _, isLocked in
            setSidebarVisible(!isLocked)
        }
    }

    /// Follows the navigation lock; once on screen, changes are applied explicitly so they
    /// can be animated (or deferred behind a fade with Reduce Motion).
    private var sidebarShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous)
    }

    private var showsSidebar: Bool {
        sidebarOverride ?? !navigation.isLocked
    }

    private var pageTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(insertion: .opacity.combined(with: .offset(y: 12)), removal: .opacity)
    }

    /// Focus mode: the sidebar fades and collapses so the focus page glides to the window's
    /// center. With Reduce Motion the content fades through the change instead.
    private func setSidebarVisible(_ isVisible: Bool) {
        guard reduceMotion else {
            withAnimation(.smooth(duration: 0.7)) { sidebarOverride = isVisible }
            return
        }
        withAnimation(.easeOut(duration: 0.2)) {
            contentOpacity = 0
        } completion: {
            sidebarOverride = isVisible
            withAnimation(.easeIn(duration: 0.25)) { contentOpacity = 1 }
        }
    }

    @ViewBuilder
    private func detail(for section: AppSection) -> some View {
        switch section {
        case .focus: FocusView()
        case .collection: CollectionView()
        case .galaxy: GalaxyView()
        case .shop: ShopView()
        case .calendar: CalendarView()
        case .settings: SettingsView()
        }
    }
}

import Observation

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case focus
    case collection
    case galaxy
    case shop
    case calendar
    case settings

    var id: Self { self }

    var title: String {
        switch self {
        case .focus: "Focus"
        case .collection: "Collection"
        case .galaxy: "Galaxy"
        case .shop: "Shop"
        case .calendar: "Calendar"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .focus: "timer"
        case .collection: "circle.hexagongrid"
        case .galaxy: "sparkles"
        case .shop: "shippingbox"
        case .calendar: "calendar"
        case .settings: "gearshape"
        }
    }
}

/// Page selection. While a focus session is in progress navigation is locked to Focus.
@MainActor
@Observable
final class AppNavigation {
    private(set) var selection: AppSection = .focus

    private let focusViewModel: FocusViewModel

    init(focusViewModel: FocusViewModel) {
        self.focusViewModel = focusViewModel
    }

    var isLocked: Bool {
        focusViewModel.isImmersive
    }

    var visibleSection: AppSection {
        isLocked ? .focus : selection
    }

    func select(_ section: AppSection) {
        guard !isLocked else { return }
        selection = section
    }
}

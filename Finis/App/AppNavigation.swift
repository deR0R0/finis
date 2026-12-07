import Observation

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case focus
    case collection
    case calendar
    case settings

    var id: Self { self }

    var title: String {
        switch self {
        case .focus: "Focus"
        case .collection: "Collection"
        case .calendar: "Calendar"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .focus: "timer"
        case .collection: "circle.hexagongrid"
        case .calendar: "calendar"
        case .settings: "gearshape"
        }
    }
}

@MainActor
@Observable
final class AppNavigation {
    var selection: AppSection = .focus
}

import FinisCore
import SwiftUI

extension PlanetVariant {
    var accentColor: Color {
        switch self {
        case .standard: Color(white: 0.72)
        case .aurora: Color(red: 0.35, green: 0.95, blue: 0.68)
        case .frost: Color(red: 0.68, green: 0.86, blue: 1)
        case .eclipse: Color(red: 1, green: 0.9, blue: 0.74)
        case .infrared: Color(red: 1, green: 0.42, blue: 0.18)
        case .golden: Color(red: 1, green: 0.78, blue: 0.26)
        }
    }

    var symbolName: String {
        switch self {
        case .standard: "globe.americas.fill"
        case .aurora: "sparkles"
        case .frost: "snowflake"
        case .eclipse: "moon.circle.fill"
        case .infrared: "thermometer.medium"
        case .golden: "crown.fill"
        }
    }
}

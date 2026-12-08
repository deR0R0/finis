import SwiftUI

enum Theme {
    enum Palette {
        static let background = Color.black
        static let accent = Color(red: 125 / 255, green: 211 / 255, blue: 252 / 255)
        static let asteroid = Color(red: 251 / 255, green: 191 / 255, blue: 36 / 255)
        static let primaryText = Color.white
        static let secondaryText = Color.white.opacity(0.6)
        static let tertiaryText = Color.white.opacity(0.38)
        static let hairline = Color.white.opacity(0.1)
        static let strongHairline = Color.white.opacity(0.18)
        static let hoverHairline = Color.white.opacity(0.3)
        static let fill = Color.white.opacity(0.04)
        static let hoverFill = Color.white.opacity(0.07)
        static let track = Color.white.opacity(0.1)
        static let sidebar = Color(white: 0.04).opacity(0.85)
    }

    enum Rarity {
        static let common = Color.white.opacity(0.55)
        static let rare = Palette.accent
        static let epic = Color(red: 167 / 255, green: 139 / 255, blue: 250 / 255)
        static let legendary = Color(red: 252 / 255, green: 211 / 255, blue: 77 / 255)
    }

    enum Radius {
        static let small: CGFloat = 6
        static let medium: CGFloat = 8
        static let large: CGFloat = 10
        static let panel: CGFloat = 18
    }

    enum Spacing {
        static let xSmall: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 20
        static let xLarge: CGFloat = 32
    }

    enum Layout {
        static let sidebarWidth: CGFloat = 200
        static let sidebarInset: CGFloat = 10
        static let titleBarInset: CGFloat = 44
        static let hairlineWidth: CGFloat = 1
    }

    enum Typography {
        static let pageTitle = Font.system(size: 22, weight: .semibold)
        static let title = Font.system(size: 17, weight: .semibold)
        static let body = Font.system(size: 13)
        static let bodyMedium = Font.system(size: 13, weight: .medium)
        static let caption = Font.system(size: 12)
        static let sectionLabel = Font.system(size: 11, weight: .medium)
        static let countdown = Font.system(size: 56, weight: .thin).monospacedDigit()
        static let mono = Font.system(size: 12, design: .monospaced)

        static let headingTracking: CGFloat = -0.4
        static let labelTracking: CGFloat = 1.2
    }
}

extension View {
    func hairlineBorder(
        _ color: Color = Theme.Palette.hairline,
        cornerRadius: CGFloat = Theme.Radius.medium
    ) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(color, lineWidth: Theme.Layout.hairlineWidth)
        }
    }
}

extension View {
    func capsuleBorder(_ color: Color = Theme.Palette.hairline) -> some View {
        overlay {
            Capsule().strokeBorder(color, lineWidth: Theme.Layout.hairlineWidth)
        }
    }
}

struct Hairline: View {
    var axis: Axis = .horizontal

    var body: some View {
        Rectangle()
            .fill(Theme.Palette.hairline)
            .frame(
                width: axis == .vertical ? Theme.Layout.hairlineWidth : nil,
                height: axis == .horizontal ? Theme.Layout.hairlineWidth : nil
            )
    }
}

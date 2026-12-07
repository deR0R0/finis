import SwiftUI

struct FlatButtonStyle: ButtonStyle {
    enum Variant {
        case primary
        case secondary
        case ghost
    }

    let variant: Variant

    func makeBody(configuration: Configuration) -> some View {
        FlatButton(variant: variant, configuration: configuration)
    }
}

extension ButtonStyle where Self == FlatButtonStyle {
    static var primary: FlatButtonStyle { FlatButtonStyle(variant: .primary) }
    static var secondary: FlatButtonStyle { FlatButtonStyle(variant: .secondary) }
    static var ghost: FlatButtonStyle { FlatButtonStyle(variant: .ghost) }
}

private struct FlatButton: View {
    let variant: FlatButtonStyle.Variant
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(Theme.Typography.bodyMedium)
            .labelStyle(FlatButtonLabelStyle())
            .foregroundStyle(foreground)
            .padding(.horizontal, Theme.Spacing.large)
            .frame(minHeight: variant == .ghost ? 30 : 38)
            .background(background, in: shape)
            .overlay {
                if variant == .secondary {
                    shape.strokeBorder(border, lineWidth: Theme.Layout.hairlineWidth)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .onHover { isHovered = $0 }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
    }

    private var foreground: Color {
        switch variant {
        case .primary: .black
        case .secondary: Theme.Palette.primaryText
        case .ghost: isHovered ? Theme.Palette.primaryText : Theme.Palette.secondaryText
        }
    }

    private var background: Color {
        switch variant {
        case .primary:
            .white.opacity(configuration.isPressed ? 0.8 : isHovered ? 0.9 : 1)
        case .secondary, .ghost:
            configuration.isPressed ? Theme.Palette.hoverFill : isHovered ? Theme.Palette.fill : .clear
        }
    }

    private var border: Color {
        isHovered ? Theme.Palette.hoverHairline : Theme.Palette.strongHairline
    }
}

private struct FlatButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Theme.Spacing.small) {
            configuration.icon
                .font(.system(size: 11, weight: .semibold))
            configuration.title
        }
    }
}

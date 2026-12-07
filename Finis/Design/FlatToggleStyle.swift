import SwiftUI

struct FlatToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: Theme.Spacing.medium) {
                configuration.label
                Spacer(minLength: Theme.Spacing.medium)
                track(isOn: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: configuration.isOn)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }

    private func track(isOn: Bool) -> some View {
        Capsule()
            .fill(isOn ? Theme.Palette.accent : Theme.Palette.track)
            .overlay {
                Capsule().strokeBorder(Theme.Palette.hairline, lineWidth: Theme.Layout.hairlineWidth)
            }
            .frame(width: 32, height: 18)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(isOn ? .black : .white)
                    .frame(width: 12, height: 12)
                    .padding(3)
            }
    }
}

extension ToggleStyle where Self == FlatToggleStyle {
    static var flat: FlatToggleStyle { FlatToggleStyle() }
}

import SwiftUI

struct FlatSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> String

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(title(option))
                        .font(Theme.Typography.caption.weight(.medium))
                        .foregroundStyle(isSelected ? Theme.Palette.primaryText : Theme.Palette.secondaryText)
                        .padding(.horizontal, Theme.Spacing.medium)
                        .frame(minHeight: 26)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: Theme.Radius.small - 2, style: .continuous)
                                    .fill(Theme.Palette.hoverFill)
                                    .hairlineBorder(Theme.Palette.strongHairline, cornerRadius: Theme.Radius.small - 2)
                                    .matchedGeometryEffect(id: "selection", in: namespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .hairlineBorder(cornerRadius: Theme.Radius.small)
        .animation(.snappy(duration: 0.2), value: selection)
    }
}

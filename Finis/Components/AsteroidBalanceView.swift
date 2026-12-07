import SwiftUI

struct AsteroidBalanceView: View {
    let balance: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.small) {
            AsteroidIcon(size: 13)
            Text(balance.formatted())
                .font(Theme.Typography.bodyMedium.monospacedDigit())
                .foregroundStyle(Theme.Palette.primaryText)
                .contentTransition(.numericText(value: Double(balance)))
                .animation(.smooth, value: balance)
            Spacer(minLength: 0)
            Text("asteroids")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .frame(height: 34)
        .hairlineBorder()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(balance) asteroids")
    }
}

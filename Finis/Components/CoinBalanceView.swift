import SwiftUI

struct CoinBalanceView: View {
    let balance: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.small) {
            Image(systemName: "circle.hexagongrid.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.Palette.coin)
            Text(balance.formatted())
                .font(Theme.Typography.bodyMedium.monospacedDigit())
                .foregroundStyle(Theme.Palette.primaryText)
                .contentTransition(.numericText(value: Double(balance)))
                .animation(.smooth, value: balance)
            Spacer(minLength: 0)
            Text("coins")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .frame(height: 34)
        .hairlineBorder()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(balance) coins")
    }
}

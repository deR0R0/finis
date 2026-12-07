import SwiftUI

struct CalendarView: View {
    var body: some View {
        VStack(spacing: Theme.Spacing.medium) {
            Image(systemName: "calendar")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(Theme.Palette.secondaryText)
                .frame(width: 44, height: 44)
                .hairlineBorder(Theme.Palette.strongHairline, cornerRadius: Theme.Radius.large)
                .padding(.bottom, Theme.Spacing.xSmall)
            Text("Calendar")
                .font(Theme.Typography.title)
                .tracking(Theme.Typography.headingTracking)
            Text("Your focus history will live here. Coming soon.")
                .font(Theme.Typography.body)
                .foregroundStyle(Theme.Palette.secondaryText)
        }
        .multilineTextAlignment(.center)
        .padding(Theme.Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

import SwiftUI

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Text(title.uppercased())
                .font(Theme.Typography.sectionLabel)
                .tracking(Theme.Typography.labelTracking)
                .foregroundStyle(Theme.Palette.tertiaryText)
            VStack(spacing: 0) {
                Hairline()
                content
                Hairline()
            }
        }
    }
}

struct SettingsRowLabel: View {
    let title: String
    let detail: String

    init(_ title: String, detail: String) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(Theme.Typography.bodyMedium)
                .foregroundStyle(Theme.Palette.primaryText)
            Text(detail)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension View {
    func settingsRow() -> some View {
        padding(.vertical, Theme.Spacing.large - 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

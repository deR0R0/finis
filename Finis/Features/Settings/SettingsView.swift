import SwiftUI

struct SettingsView: View {
    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xLarge) {
            Text("Settings")
                .font(Theme.Typography.pageTitle)
                .tracking(Theme.Typography.headingTracking)

            section("Focus") {
                row {
                    VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                        HStack(alignment: .firstTextBaseline) {
                            rowLabel(
                                "Default session length",
                                detail: "Between \(DurationFormat.label(settingsStore.durationRange.lowerBound)) and \(DurationFormat.label(settingsStore.durationRange.upperBound))."
                            )
                            Spacer()
                            Text(DurationFormat.label(settingsStore.settings.defaultSessionDuration))
                                .font(Theme.Typography.mono)
                                .foregroundStyle(Theme.Palette.primaryText)
                                .contentTransition(.numericText())
                                .animation(.snappy, value: settingsStore.settings.defaultSessionDuration)
                        }
                        FlatSlider(
                            value: Binding(
                                get: { settingsStore.settings.defaultSessionDuration },
                                set: { settingsStore.setDefaultDuration($0) }
                            ),
                            range: settingsStore.durationRange,
                            step: settingsStore.durationStep
                        )
                        .accessibilityLabel("Default session length")
                        .accessibilityValue(DurationFormat.label(settingsStore.settings.defaultSessionDuration))
                    }
                }
            }

            section("Appearance") {
                row {
                    Toggle(
                        isOn: Binding(
                            get: { settingsStore.settings.twinklingStars },
                            set: { settingsStore.setTwinklingStars($0) }
                        )
                    ) {
                        rowLabel("Twinkling stars", detail: "Animate a few stars in the background.")
                    }
                    .toggleStyle(.flat)
                }
            }
        }
        .frame(maxWidth: 560, alignment: .leading)
        .padding(.horizontal, Theme.Spacing.xLarge)
        .padding(.top, Theme.Layout.titleBarInset + Theme.Spacing.small)
        .padding(.bottom, Theme.Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .alert("Couldn’t save settings", isPresented: errorAlertIsPresented) {
            Button("OK") { settingsStore.dismissError() }
        } message: {
            Text(settingsStore.errorMessage ?? "Please try again.")
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Text(title.uppercased())
                .font(Theme.Typography.sectionLabel)
                .tracking(Theme.Typography.labelTracking)
                .foregroundStyle(Theme.Palette.tertiaryText)
            VStack(spacing: 0) {
                Hairline()
                content()
                Hairline()
            }
        }
    }

    private func row<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.vertical, Theme.Spacing.large - 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rowLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(Theme.Typography.bodyMedium)
                .foregroundStyle(Theme.Palette.primaryText)
            Text(detail)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.secondaryText)
        }
    }

    private var errorAlertIsPresented: Binding<Bool> {
        Binding(
            get: { settingsStore.errorMessage != nil },
            set: { if !$0 { settingsStore.dismissError() } }
        )
    }
}

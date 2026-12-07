import SwiftUI

struct SettingsView: View {
    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        ScrollView {
            SettingsContent()
                .frame(maxWidth: 560, alignment: .leading)
                .padding(.horizontal, Theme.Spacing.xLarge)
                .padding(.top, Theme.Layout.titleBarInset + Theme.Spacing.small)
                .padding(.bottom, Theme.Spacing.xLarge)
                .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollIndicators(.never)
        .alert("Couldn’t save settings", isPresented: errorAlertIsPresented) {
            Button("OK") { settingsStore.dismissError() }
        } message: {
            Text(settingsStore.errorMessage ?? "Please try again.")
        }
    }

    private var errorAlertIsPresented: Binding<Bool> {
        Binding(
            get: { settingsStore.errorMessage != nil },
            set: { if !$0 { settingsStore.dismissError() } }
        )
    }
}

struct SettingsContent: View {
    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xLarge) {
            Text("Settings")
                .font(Theme.Typography.pageTitle)
                .tracking(Theme.Typography.headingTracking)

            SettingsSection("Focus") {
                VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                    HStack(alignment: .firstTextBaseline) {
                        SettingsRowLabel(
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
                .settingsRow()
            }

            DeepFocusSettingsSection()

            DoNotDisturbSettingsSection()

            SettingsSection("Appearance") {
                Toggle(
                    isOn: Binding(
                        get: { settingsStore.settings.twinklingStars },
                        set: { settingsStore.setTwinklingStars($0) }
                    )
                ) {
                    SettingsRowLabel("Twinkling stars", detail: "Animate a few stars in the background.")
                }
                .toggleStyle(.flat)
                .settingsRow()
            }
        }
    }
}

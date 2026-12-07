import SwiftUI

struct DoNotDisturbSettingsSection: View {
    @Environment(SettingsStore.self) private var settingsStore
    @State private var testResult: Result<Void, FocusShortcuts.Failure>?
    @State private var isTesting = false

    var body: some View {
        SettingsSection("Do Not Disturb") {
            Toggle(
                isOn: Binding(
                    get: { settingsStore.settings.deepFocus.turnOnDoNotDisturb },
                    set: { value in settingsStore.updateDeepFocus { $0.turnOnDoNotDisturb = value } }
                )
            ) {
                SettingsRowLabel(
                    "Turn on Do Not Disturb",
                    detail: "Runs your “\(FocusShortcuts.onName)” shortcut when a session starts and “\(FocusShortcuts.offName)” when it ends."
                )
            }
            .toggleStyle(.flat)
            .settingsRow()
            Hairline()
            VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                    step(1, "In Shortcuts, make a shortcut with the Set Focus action turning Do Not Disturb on. Name it “\(FocusShortcuts.onName)”.")
                    step(2, "Make a second one turning Do Not Disturb off, named “\(FocusShortcuts.offName)”.")
                }
                HStack(spacing: Theme.Spacing.small) {
                    Button("Open Shortcuts", systemImage: "arrow.up.right", action: FocusShortcuts.openShortcutsApp)
                        .buttonStyle(.secondary)
                    Button("Test", systemImage: "play.fill", action: test)
                        .buttonStyle(.secondary)
                        .disabled(isTesting)
                    testStatus
                }
            }
            .settingsRow()
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.small) {
            Text("\(number)")
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.Palette.tertiaryText)
            Text(text)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var testStatus: some View {
        switch testResult {
        case .success:
            Label("Do Not Disturb is on", systemImage: "checkmark")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.accent)
        case let .failure(failure):
            Text(failure.localizedDescription)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.asteroid)
                .lineLimit(2)
        case nil:
            EmptyView()
        }
    }

    private func test() {
        isTesting = true
        Task {
            do throws(FocusShortcuts.Failure) {
                try await FocusShortcuts.run(FocusShortcuts.onName)
                testResult = .success(())
            } catch {
                testResult = .failure(error)
            }
            isTesting = false
        }
    }
}

import FinisCore
import SwiftUI

struct DeepFocusSettingsSection: View {
    @Environment(SettingsStore.self) private var settingsStore

    private var deepFocus: DeepFocusSettings { settingsStore.settings.deepFocus }

    private var policy: DeepFocusPolicy {
        DeepFocusPolicy(settings: deepFocus, hostBundleID: Bundle.main.bundleIdentifier)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            SettingsSection("Deep Focus") {
                Toggle(isOn: binding(\.isEnabled)) {
                    SettingsRowLabel("Block distracting apps", detail: "During a session, the windows of blocked apps are covered by Finis.")
                }
                .toggleStyle(.flat)
                .settingsRow()
                Group {
                    Hairline()
                    HStack(spacing: Theme.Spacing.medium) {
                        SettingsRowLabel("Mode", detail: modeDetail)
                        Spacer()
                        FlatSegmentedControl(selection: binding(\.mode), options: DeepFocusMode.allCases) { mode in
                            mode == .blocklist ? "Blocklist" : "Allowlist"
                        }
                        .fixedSize()
                    }
                    .settingsRow()
                    Hairline()
                    appList
                    Hairline()
                    actions
                }
                .opacity(deepFocus.isEnabled ? 1 : 0.45)
            }
            Text("Finis, Finder, System Settings and Activity Monitor are always allowed. Only apps are blocked here; websites in your browser are blocked by the Finis Focus extension.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
    }

    private var modeDetail: String {
        switch deepFocus.mode {
        case .blocklist: "Only the apps below are blocked."
        case .allowlist: "Every app except the ones below is blocked."
        }
    }

    private var appList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(deepFocus.mode == .blocklist ? "BLOCKED · \(deepFocus.blocklist.count)" : "ALLOWED · \(deepFocus.allowlist.count)")
                .font(Theme.Typography.sectionLabel)
                .tracking(Theme.Typography.labelTracking)
                .foregroundStyle(Theme.Palette.tertiaryText)
                .padding(.top, Theme.Spacing.medium)
                .padding(.bottom, Theme.Spacing.xSmall)
            if deepFocus.activeList.isEmpty {
                Text(deepFocus.mode == .blocklist ? "No apps are blocked." : "No apps are allowed besides the system apps.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .padding(.vertical, Theme.Spacing.small)
            }
            ForEach(deepFocus.activeList) { app in
                DeepFocusAppRow(app: app) {
                    settingsStore.updateDeepFocus { $0.remove(bundleID: app.bundleID) }
                }
            }
        }
        .padding(.bottom, Theme.Spacing.small)
    }

    private var actions: some View {
        HStack(spacing: Theme.Spacing.small) {
            Button("Add app…", systemImage: "plus") {
                add(InstalledApps.choose())
            }
            .buttonStyle(.secondary)
            Button("Running app…", systemImage: "macwindow") {
                let listed = Set(deepFocus.activeList.map { $0.bundleID.lowercased() })
                let app = InstalledApps.chooseRunning { listed.contains($0.lowercased()) || policy.isAlwaysAllowed(bundleID: $0) }
                add(app.map { [$0] } ?? [])
            }
            .buttonStyle(.secondary)
            Spacer()
            Button("Restore defaults") {
                settingsStore.updateDeepFocus { $0.restoreDefaults() }
            }
            .buttonStyle(.ghost)
        }
        .settingsRow()
    }

    private func add(_ apps: [DeepFocusApp]) {
        let apps = apps.filter { !policy.isAlwaysAllowed(bundleID: $0.bundleID) }
        guard !apps.isEmpty else { return }
        settingsStore.updateDeepFocus { settings in
            for app in apps {
                settings.add(app)
            }
        }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<DeepFocusSettings, Value>) -> Binding<Value> {
        Binding(
            get: { settingsStore.settings.deepFocus[keyPath: keyPath] },
            set: { value in settingsStore.updateDeepFocus { $0[keyPath: keyPath] = value } }
        )
    }
}

private struct DeepFocusAppRow: View {
    let app: DeepFocusApp
    let remove: () -> Void

    @State private var isHovered = false

    var body: some View {
        let icon = InstalledApps.icon(for: app.bundleID)
        HStack(spacing: Theme.Spacing.medium) {
            Group {
                if let icon {
                    Image(nsImage: icon)
                        .resizable()
                } else {
                    Image(systemName: "app.dashed")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(Theme.Palette.tertiaryText)
                }
            }
            .frame(width: 22, height: 22)
            Text(app.name)
                .font(Theme.Typography.body)
                .foregroundStyle(icon == nil ? Theme.Palette.tertiaryText : Theme.Palette.primaryText)
                .lineLimit(1)
            if icon == nil {
                Text("Not installed")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
            }
            Spacer(minLength: Theme.Spacing.small)
            Button(action: remove) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isHovered ? Theme.Palette.primaryText : Theme.Palette.tertiaryText)
                    .frame(width: 22, height: 22)
                    .background(isHovered ? Theme.Palette.hoverFill : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .help("Remove \(app.name)")
            .accessibilityLabel("Remove \(app.name)")
        }
        .padding(.vertical, 5)
    }
}

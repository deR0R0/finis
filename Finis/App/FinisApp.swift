import SwiftUI

@main
@MainActor
struct FinisApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var dependencies = AppDependencies()

    var body: some Scene {
        Window("Finis", id: "main") {
            RootView()
                .environment(dependencies.navigation)
                .environment(dependencies.focusViewModel)
                .environment(dependencies.settingsStore)
                .frame(minWidth: 680, minHeight: 600)
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 900, height: 680)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    dependencies.navigation.selection = .settings
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

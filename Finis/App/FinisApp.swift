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
                .environment(dependencies.playerModel)
                .environment(dependencies.historyModel)
                .environment(dependencies.focusViewModel)
                .environment(dependencies.shopViewModel)
                .environment(dependencies.settingsStore)
                .frame(minWidth: 680, minHeight: 600)
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 900, height: 680)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    dependencies.navigation.select(.settings)
                }
                .keyboardShortcut(",", modifiers: .command)
                .disabled(dependencies.navigation.isLocked)
            }
            #if DEBUG
            CommandMenu("Debug") {
                Button("Seed Sample Month", action: dependencies.debugTools.seedSampleMonth)
                Button("Add 10,000 Asteroids") { dependencies.debugTools.addAsteroids() }
                Button("Use Up Focus Planet", action: dependencies.debugTools.useUpFocusPlanet)
                Button("Start Test Session (2 min)") { dependencies.debugTools.startTestSession() }
                    .disabled(dependencies.focusViewModel.runningSession != nil)
                Divider()
                Button("Reset Progress", action: dependencies.debugTools.resetProgress)
            }
            #endif
        }
    }
}

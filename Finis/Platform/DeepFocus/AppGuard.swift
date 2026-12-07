import AppKit
import FinisCore
import Observation
import os
import SwiftUI

/// Deep Focus enforcement. While a session runs with Deep Focus on, it watches which app
/// comes to the front; a blocked app is hidden and covered by the Finis shield.
@MainActor
@Observable
final class AppGuard {
    private(set) var blockedAppName = ""

    @ObservationIgnored private let focusViewModel: FocusViewModel
    @ObservationIgnored private let settingsStore: SettingsStore
    @ObservationIgnored private var policy: DeepFocusPolicy
    @ObservationIgnored private var activationObserver: NSObjectProtocol?
    @ObservationIgnored private var shieldPresentedAt = Date.distantPast
    @ObservationIgnored private var doNotDisturbIsOn = false
    @ObservationIgnored private lazy var shield = ShieldPresenter { [unowned self] in
        AnyView(ShieldView()
            .environment(self)
            .environment(focusViewModel)
            .environment(settingsStore))
    }

    /// Activations of other apps right after blocking are the system reacting to the hide,
    /// not the user switching away, so they don't dismiss the shield.
    private static let settleInterval: TimeInterval = 1
    private static let logger = Logger(subsystem: "com.rorozee1.finis", category: "DeepFocus")

    private struct State: Equatable {
        var sessionID: UUID?
        var settings: DeepFocusSettings
    }

    init(focusViewModel: FocusViewModel, settingsStore: SettingsStore) {
        self.focusViewModel = focusViewModel
        self.settingsStore = settingsStore
        policy = DeepFocusPolicy(settings: settingsStore.settings.deepFocus, hostBundleID: Bundle.main.bundleIdentifier)
        Task { [weak self, focusViewModel, settingsStore] in
            let states = Observations {
                State(sessionID: focusViewModel.runningSession?.id, settings: settingsStore.settings.deepFocus)
            }
            var previous: State?
            for await state in states where state != previous {
                guard let self else { break }
                previous = state
                self.apply(state)
            }
        }
    }

    func returnToFocus() {
        shield.dismiss()
        showMainWindow()
    }

    private func apply(_ state: State) {
        policy = DeepFocusPolicy(settings: state.settings, hostBundleID: Bundle.main.bundleIdentifier)
        let isRunning = state.sessionID != nil
        if isRunning && state.settings.isEnabled {
            startGuarding()
        } else {
            stopGuarding(sessionEnded: !isRunning)
        }
        let wantsDoNotDisturb = isRunning && state.settings.turnOnDoNotDisturb
        if wantsDoNotDisturb != doNotDisturbIsOn {
            doNotDisturbIsOn = wantsDoNotDisturb
            Task { try? await FocusShortcuts.run(wantsDoNotDisturb ? FocusShortcuts.onName : FocusShortcuts.offName) }
        }
    }

    private func startGuarding() {
        if activationObserver == nil {
            activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                MainActor.assumeIsolated { self?.handleActivation(of: app) }
            }
            Self.logger.info("Deep Focus guarding")
        }
        handleActivation(of: NSWorkspace.shared.frontmostApplication)
    }

    private func stopGuarding(sessionEnded: Bool) {
        guard let activationObserver else { return }
        NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
        self.activationObserver = nil
        Self.logger.info("Deep Focus stopped")
        guard shield.isVisible else { return }
        shield.dismiss()
        if sessionEnded { showMainWindow() }
    }

    private func handleActivation(of app: NSRunningApplication?) {
        guard let app, app != .current else { return }
        if policy.isBlocked(bundleID: app.bundleIdentifier) {
            block(app)
        } else if shield.isVisible, Date.now.timeIntervalSince(shieldPresentedAt) > Self.settleInterval {
            shield.dismiss()
            Self.logger.info("Shield dismissed for \(app.bundleIdentifier ?? "?", privacy: .public)")
        }
    }

    private func block(_ app: NSRunningApplication) {
        blockedAppName = app.localizedName ?? "This app"
        shield.present()
        shieldPresentedAt = .now
        // Taking activation from the blocked app is reliable; a plain activate() is only a request.
        if !NSRunningApplication.current.activate(from: app, options: []) {
            NSApp.activate()
        }
        app.hide()
        Self.logger.info("Blocked \(app.bundleIdentifier ?? "?", privacy: .public)")
    }

    private func showMainWindow() {
        NSApp.activate()
        NSApp.windows.first { $0.canBecomeMain && !($0 is NSPanel) }?.makeKeyAndOrderFront(nil)
    }
}

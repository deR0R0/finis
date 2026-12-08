import AppKit
import FinisCore
import Observation
import os
import SwiftUI

/// Deep Focus enforcement. While a session runs with Deep Focus on, every window of a blocked
/// app is covered by a Finis overlay. A blocked app may come to the front, but the overlay of
/// its front window takes the keyboard, so it never receives keystrokes.
@MainActor
final class AppGuard {
    private let focusViewModel: FocusViewModel
    private let settingsStore: SettingsStore
    private var policy: DeepFocusPolicy
    private var isGuarding = false
    private var observers: [NSObjectProtocol] = []
    private var blockedApps: [pid_t: NSRunningApplication] = [:]
    private var tracker: Timer?
    private var doNotDisturbIsOn = false
    private var windowlessSince: Date?
    private var revealing: (window: Int, pid: pid_t)?
    private lazy var overlays = WindowOverlayPresenter { [unowned self] window in
        AnyView(BlockedWindowOverlay(
            appName: blockedApps[window.pid]?.localizedName ?? "This app",
            reveal: { [unowned self] in reveal(window.number, of: window.pid) },
            returnToFocus: { [unowned self] in showMainWindow() },
            giveUp: { [unowned self] in
                showMainWindow()
                focusViewModel.isConfirmingGiveUp = true
            }
        )
        .environment(focusViewModel))
    }

    private static let trackingInterval: TimeInterval = 1.0 / 8
    private static let windowlessGrace: TimeInterval = 1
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
        if !isGuarding {
            isGuarding = true
            let center = NSWorkspace.shared.notificationCenter
            observers = [
                NSWorkspace.didActivateApplicationNotification,
                NSWorkspace.didLaunchApplicationNotification,
                NSWorkspace.didTerminateApplicationNotification,
                NSWorkspace.didHideApplicationNotification,
                NSWorkspace.didUnhideApplicationNotification,
                NSWorkspace.activeSpaceDidChangeNotification
            ].map { name in
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                    let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                    MainActor.assumeIsolated { self?.handle(name, of: app) }
                }
            }
            Self.logger.notice("Deep Focus guarding (\(self.policy.settings.mode.rawValue, privacy: .public), \(self.policy.settings.activeList.count) listed)")
        }
        refreshBlockedApps()
        cover(activated: NSWorkspace.shared.frontmostApplication)
    }

    private func stopGuarding(sessionEnded: Bool) {
        guard isGuarding else { return }
        isGuarding = false
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
        blockedApps = [:]
        windowlessSince = nil
        revealing = nil
        updateTracking()
        let wasCovering = !overlays.frames.isEmpty
        overlays.removeAll()
        Self.logger.notice("Deep Focus stopped")
        if sessionEnded && wasCovering { showMainWindow() }
    }

    private func handle(_ name: Notification.Name, of app: NSRunningApplication?) {
        switch name {
        case NSWorkspace.didActivateApplicationNotification where app == .current:
            if overlays.hasKeyOverlay { mainWindow?.makeKeyAndOrderFront(nil) }
        case NSWorkspace.didActivateApplicationNotification:
            if revealing?.pid != app?.processIdentifier { revealing = nil }
            cover(activated: app)
        case NSWorkspace.didTerminateApplicationNotification:
            if let app, blockedApps.removeValue(forKey: app.processIdentifier) != nil {
                overlays.removeAll(ownedBy: app.processIdentifier)
                updateTracking()
            }
        case NSWorkspace.didLaunchApplicationNotification:
            refreshBlockedApps()
        default:
            coverWindows()
        }
    }

    private func refreshBlockedApps() {
        let apps = NSWorkspace.shared.runningApplications.filter { app in
            app != .current && app.activationPolicy != .prohibited && policy.isBlocked(bundleID: app.bundleIdentifier)
        }
        blockedApps = Dictionary(apps.map { ($0.processIdentifier, $0) }) { first, _ in first }
        updateTracking()
        coverWindows()
    }

    /// Tracks blocked windows only while blocked apps are running.
    private func updateTracking() {
        guard isGuarding, !blockedApps.isEmpty else {
            tracker?.invalidate()
            tracker = nil
            return
        }
        guard tracker == nil else { return }
        let timer = Timer(timeInterval: Self.trackingInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.coverWindows() }
        }
        timer.tolerance = Self.trackingInterval / 4
        RunLoop.main.add(timer, forMode: .common)
        tracker = timer
    }

    private func coverWindows(reclaimingKeyboard: Bool = false) {
        guard isGuarding else { return }
        let windows = BlockedWindows.onScreen(ownedBy: Set(blockedApps.keys))
        let change = overlays.update(windows)
        if change.added > 0 || change.removed > 0 {
            let frames = overlays.frames.map { "\($0.key)=\(NSStringFromRect($0.value))" }.sorted().joined(separator: " ")
            Self.logger.notice("Overlays +\(change.added) -\(change.removed): \(frames, privacy: .public)")
        } else if change.reordered > 0 {
            Self.logger.info("Reordered \(change.reordered) overlays")
        }
        takeKeyboard(in: windows, force: reclaimingKeyboard)
        if let revealing, let window = windows.first(where: { $0.number == revealing.window }), overlays.raise(window) {
            self.revealing = nil
        }
    }

    /// Keeps the overlay of the active blocked app's front window key. An active blocked app
    /// without windows is hidden after a short grace, since a new window may still be opening.
    private func takeKeyboard(in windows: [BlockedWindow], force: Bool) {
        guard let app = NSWorkspace.shared.frontmostApplication, blockedApps[app.processIdentifier] != nil else {
            windowlessSince = nil
            return
        }
        guard let window = windows.first(where: { $0.pid == app.processIdentifier }) else {
            let since = windowlessSince ?? .now
            windowlessSince = since
            if Date.now.timeIntervalSince(since) >= Self.windowlessGrace {
                windowlessSince = nil
                app.hide()
                Self.logger.notice("Hid windowless \(app.bundleIdentifier ?? "?", privacy: .public)")
            }
            return
        }
        windowlessSince = nil
        if overlays.focus(window, force: force) {
            Self.logger.notice("Overlay \(window.number) took the keyboard from \(app.bundleIdentifier ?? "?", privacy: .public)")
        }
    }

    private func cover(activated app: NSRunningApplication?) {
        guard isGuarding, let app, app != .current, policy.isBlocked(bundleID: app.bundleIdentifier) else { return }
        if blockedApps[app.processIdentifier] == nil {
            blockedApps[app.processIdentifier] = app
            updateTracking()
        }
        Self.logger.notice("Blocked \(app.bundleIdentifier ?? "?", privacy: .public) came to the front")
        coverWindows(reclaimingKeyboard: true)
    }

    /// A click on an overlay brings its window forward: the blocked app is activated, taking
    /// activation from the front app (Finis can't activate other apps while inactive), and once
    /// its windows are up, the clicked overlay is raised over the app's other windows.
    private func reveal(_ windowNumber: Int, of pid: pid_t) {
        guard let app = blockedApps[pid] else { return }
        revealing = (windowNumber, pid)
        if app.isActive { return coverWindows() }
        let front = NSWorkspace.shared.frontmostApplication
        if !(front.map { app.activate(from: $0, options: .activateAllWindows) } ?? false) {
            app.activate(options: .activateAllWindows)
        }
    }

    private var mainWindow: NSWindow? {
        NSApp.windows.first { $0.canBecomeMain && !($0 is NSPanel) }
    }

    private func showMainWindow() {
        NSApp.activate()
        mainWindow?.makeKeyAndOrderFront(nil)
    }
}

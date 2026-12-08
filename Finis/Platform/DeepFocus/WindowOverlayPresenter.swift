import AppKit
import SwiftUI

/// One Finis overlay per blocked window, matching its frame and ordered directly above it,
/// so the blocked app is covered without floating over other apps. The overlay of the active
/// blocked app's front window is key, so keystrokes land in Finis instead of the blocked app.
@MainActor
final class WindowOverlayPresenter {
    private var panels: [Int: OverlayPanel] = [:]
    private let makeContent: (BlockedWindow) -> AnyView

    var frames: [Int: CGRect] { panels.mapValues(\.frame) }
    var hasKeyOverlay: Bool { NSApp.keyWindow is OverlayPanel }

    init(content: @escaping (BlockedWindow) -> AnyView) {
        makeContent = content
    }

    /// Covers `windows` and drops overlays whose window is gone, minimized or hidden. Overlays on
    /// another Space stay with their window there.
    func update(_ windows: [BlockedWindow]) -> (added: Int, removed: Int, reordered: Int) {
        var added = 0
        var reordered = 0
        var overlays = Set(panels.values.map(\.windowNumber))
        for window in windows {
            let panel = panels[window.number] ?? {
                added += 1
                let panel = OverlayPanel(frame: window.frame, pid: window.pid)
                panel.contentView = FirstMouseHostingView(rootView: makeContent(window))
                panels[window.number] = panel
                overlays.insert(panel.windowNumber)
                return panel
            }()
            if panel.frame != window.frame {
                panel.setFrame(window.frame, display: true)
            }
            if !panel.isVisible || !isCovering(window, with: panel, overlays: overlays) {
                panel.order(.above, relativeTo: window.number)
                reordered += 1
            }
        }
        let visible = Set(windows.map(\.number))
        let stale = panels.filter { !visible.contains($0.key) && $0.value.isOnActiveSpace }
        stale.forEach { close($0.key) }
        return (added, stale.count, reordered)
    }

    /// The overlay is in front of its window with only blocked windows (such as the app's child
    /// windows, which stay grouped with their parent) or other overlays in between.
    private func isCovering(_ window: BlockedWindow, with panel: OverlayPanel, overlays: Set<Int>) -> Bool {
        for (number, pid) in window.windowsInFront.reversed() {
            if number == panel.windowNumber { return true }
            guard pid == window.pid || panels[number] != nil || overlays.contains(number) else { return false }
        }
        return false
    }

    /// Makes the overlay of `window` key. `force` reclaims keyboard focus that AppKit still
    /// reports as ours after another app took it.
    func focus(_ window: BlockedWindow, force: Bool = false) -> Bool {
        guard let panel = panels[window.number], force || !panel.isKeyWindow else { return false }
        panel.makeKey()
        return true
    }

    /// Brings the overlay of `window` to the front if only its own app's windows and overlays
    /// are in front of it, so tracking keeps it there.
    func raise(_ window: BlockedWindow) -> Bool {
        guard let panel = panels[window.number],
              window.windowsInFront.allSatisfy({ $0.pid == window.pid || isOverlay($0.number) }) else { return false }
        if window.windowsInFront.first?.number != panel.windowNumber {
            panel.orderFrontRegardless()
        }
        return true
    }

    private func isOverlay(_ number: Int) -> Bool {
        panels.values.contains { $0.windowNumber == number }
    }

    func removeAll(ownedBy pid: pid_t? = nil) {
        panels.filter { pid == nil || $0.value.pid == pid }.keys.forEach(close)
    }

    private func close(_ number: Int) {
        panels.removeValue(forKey: number)?.orderOut(nil)
    }
}

private final class OverlayPanel: NSPanel {
    let pid: pid_t

    init(frame: CGRect, pid: pid_t) {
        self.pid = pid
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .black
        isOpaque = true
        hasShadow = false
        animationBehavior = .none
        becomesKeyOnlyIfNeeded = false
    }

    override var canBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool { true }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown, .keyUp, .flagsChanged: break
        default: super.sendEvent(event)
        }
    }
}

private final class FirstMouseHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

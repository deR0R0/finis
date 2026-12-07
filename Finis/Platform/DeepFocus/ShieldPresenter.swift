import AppKit
import SwiftUI

/// Full-screen Finis shields, one per display, above full-screen apps and the menu bar.
@MainActor
final class ShieldPresenter {
    private var panels: [ShieldPanel] = []
    private let makeContent: () -> AnyView

    var isVisible: Bool { !panels.isEmpty }

    init(content: @escaping () -> AnyView) {
        makeContent = content
    }

    func present() {
        guard panels.isEmpty else {
            panels.first?.makeKeyAndOrderFront(nil)
            return
        }
        let animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panels = NSScreen.screens.map { screen in
            let panel = ShieldPanel(screen: screen)
            panel.contentView = NSHostingView(rootView: makeContent())
            panel.alphaValue = animates ? 0 : 1
            panel.orderFrontRegardless()
            return panel
        }
        panels.first?.makeKey()
        guard animates else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panels.forEach { $0.animator().alphaValue = 1 }
        }
    }

    func dismiss() {
        let closing = panels
        panels = []
        guard !closing.isEmpty else { return }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            closing.forEach { $0.orderOut(nil) }
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            closing.forEach { $0.animator().alphaValue = 0 }
        } completionHandler: {
            MainActor.assumeIsolated { closing.forEach { $0.orderOut(nil) } }
        }
    }
}

private final class ShieldPanel: NSPanel {
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .black
        isOpaque = true
        hasShadow = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
}

import AppKit
import CoreGraphics

/// An on-screen, normal-level window of a blocked app, in AppKit screen coordinates.
struct BlockedWindow {
    let number: Int
    let pid: pid_t
    let frame: CGRect
    /// The normal-level windows in front of it, front to back.
    let windowsInFront: ArraySlice<(number: Int, pid: pid_t)>
}

enum BlockedWindows {
    /// Smaller windows are helper or offscreen-sized windows, not app content.
    private static let minimumSide: CGFloat = 40

    /// Front-to-back on-screen windows owned by `pids`. Owner pids, layers and bounds don't
    /// require Screen Recording permission, even from the sandbox.
    static func onScreen(ownedBy pids: Set<pid_t>) -> [BlockedWindow] {
        guard !pids.isEmpty,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]],
              let primaryHeight = NSScreen.screens.first?.frame.height else { return [] }
        var windows: [BlockedWindow] = []
        var inFront: [(number: Int, pid: pid_t)] = []
        inFront.reserveCapacity(info.count)
        for window in info where window[kCGWindowLayer] as? Int == 0 {
            guard let number = window[kCGWindowNumber] as? Int, let pid = window[kCGWindowOwnerPID] as? pid_t else { continue }
            defer { inFront.append((number, pid)) }
            guard pids.contains(pid),
                  (window[kCGWindowAlpha] as? Double ?? 1) > 0,
                  let bounds = window[kCGWindowBounds] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds),
                  rect.width >= minimumSide, rect.height >= minimumSide else { continue }
            let frame = CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
            windows.append(BlockedWindow(number: number, pid: pid, frame: frame, windowsInFront: inFront[...]))
        }
        return windows
    }
}

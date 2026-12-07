import AppKit
import FinisCore
import UniformTypeIdentifiers

/// Looks up apps through Launch Services, which works from the sandbox.
@MainActor
enum InstalledApps {
    private static var icons: [String: NSImage?] = [:]

    /// The app's icon, or `nil` if it isn't installed.
    static func icon(for bundleID: String) -> NSImage? {
        if let icon = icons[bundleID] { return icon }
        let icon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            NSWorkspace.shared.icon(forFile: $0.path)
        }
        icons[bundleID] = icon
        return icon
    }

    /// Regular apps that are running now, excluding Finis, sorted by name.
    static func running() -> [DeepFocusApp] {
        let apps = NSWorkspace.shared.runningApplications.compactMap { app -> DeepFocusApp? in
            guard app.activationPolicy == .regular, app != .current,
                  let bundleID = app.bundleIdentifier else { return nil }
            return DeepFocusApp(bundleID: bundleID, name: app.localizedName ?? bundleID)
        }
        return Array(Set(apps)).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Pops up a menu of running apps at the pointer and returns the chosen one.
    static func chooseRunning(excluding excluded: (String) -> Bool) -> DeepFocusApp? {
        let apps = running().filter { !excluded($0.bundleID) }
        let picker = MenuPicker()
        let menu = NSMenu()
        for app in apps {
            let item = NSMenuItem(title: app.name, action: #selector(MenuPicker.pick(_:)), keyEquivalent: "")
            item.target = picker
            item.representedObject = app.bundleID
            if let icon = icon(for: app.bundleID)?.copy() as? NSImage {
                icon.size = NSSize(width: 16, height: 16)
                item.image = icon
            }
            menu.addItem(item)
        }
        if apps.isEmpty {
            let item = NSMenuItem(title: "No other apps are running", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        return apps.first { $0.bundleID == picker.picked }
    }

    /// Asks the user to pick applications, starting in /Applications.
    static func choose() -> [DeepFocusApp] {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = false
        panel.prompt = "Add"
        panel.message = "Choose apps for Deep Focus"
        guard panel.runModal() == .OK else { return [] }
        return panel.urls.compactMap(app(at:))
    }

    private static func app(at url: URL) -> DeepFocusApp? {
        guard let bundle = Bundle(url: url), let bundleID = bundle.bundleIdentifier else { return nil }
        let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent
        return DeepFocusApp(bundleID: bundleID, name: name)
    }
}

private final class MenuPicker: NSObject {
    var picked: String?

    @objc func pick(_ sender: NSMenuItem) {
        picked = sender.representedObject as? String
    }
}

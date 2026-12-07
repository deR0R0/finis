import AppKit
import os

/// Turns Do Not Disturb on and off through two user-made shortcuts, since macOS has no
/// public API for Focus. Shortcuts run headless through the `shortcuts` command-line tool,
/// which works from the sandbox and reports a missing shortcut instead of showing an alert.
@MainActor
enum FocusShortcuts {
    static let onName = "Finis Focus On"
    static let offName = "Finis Focus Off"

    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private static let tool = URL(filePath: "/usr/bin/shortcuts")
    private static let logger = Logger(subsystem: "com.rorozee1.finis", category: "DeepFocus")

    static func openShortcutsApp() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.shortcuts") else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    static func run(_ name: String) async throws(Failure) {
        do {
            let (status, output) = try await runTool(arguments: ["run", name])
            guard status == 0 else {
                logger.error("Shortcut \(name, privacy: .public) failed: \(output, privacy: .public)")
                throw Failure(errorDescription: output.contains("find shortcut")
                    ? "Couldn’t find a shortcut named “\(name)”."
                    : "“\(name)” didn’t finish. Open it in Shortcuts to check it.")
            }
            logger.info("Ran shortcut \(name, privacy: .public)")
        } catch let failure as Failure {
            throw failure
        } catch {
            try await openURL(for: name)
        }
    }

    /// Fallback if the tool can't be launched: the URL scheme opens Shortcuts to run it.
    private static func openURL(for name: String) async throws(Failure) {
        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "run-shortcut"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        do {
            guard let url = components.url else { throw URLError(.badURL) }
            try await NSWorkspace.shared.open(url, configuration: configuration)
            logger.info("Opened shortcut \(name, privacy: .public) in Shortcuts")
        } catch {
            throw Failure(errorDescription: "Couldn’t run “\(name)”: \(error.localizedDescription)")
        }
    }

    private static func runTool(arguments: [String]) async throws -> (Int32, String) {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        return try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { process in
                let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                continuation.resume(returning: (process.terminationStatus, output.trimmingCharacters(in: .whitespacesAndNewlines)))
            }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

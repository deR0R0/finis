import Foundation

public enum DeepFocusMode: String, Codable, CaseIterable, Sendable {
    /// Every app runs except the listed ones.
    case blocklist
    /// Only the listed apps (and the always-allowed system apps) run.
    case allowlist
}

public struct DeepFocusApp: Codable, Hashable, Sendable, Identifiable {
    public var bundleID: String
    public var name: String

    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

public struct DeepFocusSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var mode: DeepFocusMode
    public var blocklist: [DeepFocusApp]
    public var allowlist: [DeepFocusApp]
    public var turnOnDoNotDisturb: Bool

    public init(
        isEnabled: Bool = true,
        mode: DeepFocusMode = .blocklist,
        blocklist: [DeepFocusApp] = DeepFocusDefaults.blocklist,
        allowlist: [DeepFocusApp] = DeepFocusDefaults.allowlist,
        turnOnDoNotDisturb: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.mode = mode
        self.blocklist = blocklist
        self.allowlist = allowlist
        self.turnOnDoNotDisturb = turnOnDoNotDisturb
    }

    /// The list the current mode uses. Both lists persist, so switching modes never loses either.
    public var activeList: [DeepFocusApp] {
        get { mode == .blocklist ? blocklist : allowlist }
        set {
            switch mode {
            case .blocklist: blocklist = newValue
            case .allowlist: allowlist = newValue
            }
        }
    }

    /// Adds an app to the active list; returns `false` if it is already listed.
    @discardableResult
    public mutating func add(_ app: DeepFocusApp) -> Bool {
        guard !activeList.contains(where: { $0.bundleID.caseInsensitiveCompare(app.bundleID) == .orderedSame }) else {
            return false
        }
        activeList.append(app)
        return true
    }

    public mutating func remove(bundleID: String) {
        activeList.removeAll { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    /// Resets the active list to its defaults, leaving the other list untouched.
    public mutating func restoreDefaults() {
        activeList = mode == .blocklist ? DeepFocusDefaults.blocklist : DeepFocusDefaults.allowlist
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, mode, blocklist, allowlist, turnOnDoNotDisturb
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        mode = (try? values.decodeIfPresent(DeepFocusMode.self, forKey: .mode)) ?? .blocklist
        blocklist = try values.decodeIfPresent([DeepFocusApp].self, forKey: .blocklist) ?? DeepFocusDefaults.blocklist
        allowlist = try values.decodeIfPresent([DeepFocusApp].self, forKey: .allowlist) ?? DeepFocusDefaults.allowlist
        turnOnDoNotDisturb = try values.decodeIfPresent(Bool.self, forKey: .turnOnDoNotDisturb) ?? false
    }
}

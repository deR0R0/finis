import Foundation

/// Decides whether an app may come to the front during a focus session.
public struct DeepFocusPolicy: Equatable, Sendable {
    public let settings: DeepFocusSettings
    private let alwaysAllowed: Set<String>
    private let listed: Set<String>

    /// - Parameter hostBundleID: The app enforcing the policy; it is always allowed.
    public init(settings: DeepFocusSettings, hostBundleID: String?) {
        self.settings = settings
        alwaysAllowed = Set(DeepFocusDefaults.alwaysAllowed.union([hostBundleID].compactMap { $0 }).map { $0.lowercased() })
        listed = Set(settings.activeList.map { $0.bundleID.lowercased() })
    }

    public func isAlwaysAllowed(bundleID: String) -> Bool {
        let id = bundleID.lowercased()
        return alwaysAllowed.contains(id) || DeepFocusDefaults.alwaysAllowedPrefixes.contains { id.hasPrefix($0.lowercased()) }
    }

    public func isBlocked(bundleID: String?) -> Bool {
        guard settings.isEnabled, let bundleID, !isAlwaysAllowed(bundleID: bundleID) else { return false }
        let isListed = listed.contains(bundleID.lowercased())
        switch settings.mode {
        case .blocklist: return isListed
        case .allowlist: return !isListed
        }
    }
}

import Foundation
import FinisCore
import Testing

@Suite
struct DeepFocusTests {
    private let host = "com.rorozee1.finis"
    private let calculator = DeepFocusApp(bundleID: "com.apple.calculator", name: "Calculator")

    private func policy(_ settings: DeepFocusSettings) -> DeepFocusPolicy {
        DeepFocusPolicy(settings: settings, hostBundleID: host)
    }

    @Test
    func blocklistBlocksOnlyListedApps() {
        let policy = policy(DeepFocusSettings(mode: .blocklist, blocklist: [calculator], allowlist: []))

        #expect(policy.isBlocked(bundleID: "com.apple.calculator"))
        #expect(policy.isBlocked(bundleID: "COM.APPLE.CALCULATOR"))
        #expect(!policy.isBlocked(bundleID: "com.apple.TextEdit"))
        #expect(!policy.isBlocked(bundleID: nil))
    }

    @Test
    func allowlistBlocksEverythingUnlisted() {
        let policy = policy(DeepFocusSettings(mode: .allowlist, blocklist: [], allowlist: [calculator]))

        #expect(!policy.isBlocked(bundleID: "com.apple.calculator"))
        #expect(policy.isBlocked(bundleID: "com.apple.TextEdit"))
        #expect(policy.isBlocked(bundleID: "com.hnc.Discord"))
        #expect(!policy.isBlocked(bundleID: nil))
    }

    @Test
    func alwaysAllowedAppsWinInBothModes() {
        let system = ["com.apple.finder", "com.apple.systempreferences", "com.apple.ActivityMonitor", "com.apple.inputmethod.Kotoeri", host]
        let listedSystem = system.map { DeepFocusApp(bundleID: $0, name: $0) }
        for settings in [
            DeepFocusSettings(mode: .blocklist, blocklist: listedSystem, allowlist: []),
            DeepFocusSettings(mode: .allowlist, blocklist: [], allowlist: [])
        ] {
            let policy = policy(settings)
            for bundleID in system {
                #expect(!policy.isBlocked(bundleID: bundleID))
            }
        }
    }

    @Test
    func hostIsInjectedNotHardcoded() {
        let settings = DeepFocusSettings(mode: .allowlist, blocklist: [], allowlist: [])

        #expect(DeepFocusPolicy(settings: settings, hostBundleID: nil).isBlocked(bundleID: host))
        #expect(!DeepFocusPolicy(settings: settings, hostBundleID: host).isBlocked(bundleID: host))
    }

    @Test
    func disabledPolicyBlocksNothing() {
        let policy = policy(DeepFocusSettings(isEnabled: false, mode: .allowlist, allowlist: []))

        #expect(!policy.isBlocked(bundleID: "com.hnc.Discord"))
    }

    @Test
    func defaultsAreSensible() {
        let settings = DeepFocusSettings()
        let policy = policy(settings)

        #expect(settings.isEnabled)
        #expect(settings.mode == .blocklist)
        #expect(!settings.turnOnDoNotDisturb)
        #expect(settings.blocklist == DeepFocusDefaults.blocklist)
        #expect(settings.allowlist == DeepFocusDefaults.allowlist)
        #expect(policy.isBlocked(bundleID: "com.hnc.Discord"))
        #expect(!policy.isBlocked(bundleID: "com.apple.dt.Xcode"))
        for list in [DeepFocusDefaults.blocklist, DeepFocusDefaults.allowlist] {
            #expect(Set(list.map(\.bundleID)).count == list.count)
            #expect(list.allSatisfy { !policy.isAlwaysAllowed(bundleID: $0.bundleID) })
        }
    }

    @Test
    func modeSwitchingPreservesBothLists() {
        var settings = DeepFocusSettings(blocklist: [], allowlist: [])
        let added = settings.add(calculator)
        let addedAgain = settings.add(DeepFocusApp(bundleID: "COM.apple.calculator", name: "Calculator"))
        #expect(added)
        #expect(!addedAgain)
        settings.mode = .allowlist
        #expect(settings.activeList.isEmpty)
        settings.add(DeepFocusApp(bundleID: "com.apple.Notes", name: "Notes"))
        settings.mode = .blocklist

        #expect(settings.activeList == [calculator])
        #expect(settings.allowlist.map(\.bundleID) == ["com.apple.Notes"])
        settings.remove(bundleID: "com.apple.calculator")
        #expect(settings.blocklist.isEmpty)
        #expect(settings.allowlist.count == 1)
    }

    @Test
    func restoreDefaultsOnlyResetsActiveList() {
        var settings = DeepFocusSettings(mode: .allowlist, blocklist: [calculator], allowlist: [])
        settings.restoreDefaults()

        #expect(settings.allowlist == DeepFocusDefaults.allowlist)
        #expect(settings.blocklist == [calculator])
    }

    @Test
    func roundTripsThroughCodable() throws {
        var settings = AppSettings()
        settings.deepFocus = DeepFocusSettings(isEnabled: false, mode: .allowlist, blocklist: [calculator], allowlist: [], turnOnDoNotDisturb: true)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))

        #expect(decoded == settings)
    }

    @Test
    func oldSettingsDecodeWithDefaults() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"defaultSessionDuration":1800,"twinklingStars":false}"#.utf8))

        #expect(settings.defaultSessionDuration == 1800)
        #expect(!settings.twinklingStars)
        #expect(settings.deepFocus == DeepFocusSettings())
    }

    @Test
    func partialDeepFocusDecodesWithDefaults() throws {
        let settings = try JSONDecoder().decode(DeepFocusSettings.self, from: Data(#"{"mode":"allowlist","blocklist":[]}"#.utf8))

        #expect(settings.isEnabled)
        #expect(settings.mode == .allowlist)
        #expect(settings.blocklist.isEmpty)
        #expect(settings.allowlist == DeepFocusDefaults.allowlist)
        #expect(!settings.turnOnDoNotDisturb)
    }
}

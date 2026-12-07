import Foundation

public enum DeepFocusDefaults {
    public static let blocklist: [DeepFocusApp] = [
        DeepFocusApp(bundleID: "com.hnc.Discord", name: "Discord"),
        DeepFocusApp(bundleID: "com.apple.MobileSMS", name: "Messages"),
        DeepFocusApp(bundleID: "com.tinyspeck.slackmacgap", name: "Slack"),
        DeepFocusApp(bundleID: "net.whatsapp.WhatsApp", name: "WhatsApp"),
        DeepFocusApp(bundleID: "ru.keepcoder.Telegram", name: "Telegram"),
        DeepFocusApp(bundleID: "com.spotify.client", name: "Spotify"),
        DeepFocusApp(bundleID: "com.apple.Music", name: "Music"),
        DeepFocusApp(bundleID: "com.apple.TV", name: "TV"),
        DeepFocusApp(bundleID: "com.valvesoftware.steam", name: "Steam"),
        DeepFocusApp(bundleID: "net.battle.app", name: "Battle.net"),
        DeepFocusApp(bundleID: "com.epicgames.EpicGamesLauncher", name: "Epic Games Launcher")
    ]

    public static let allowlist: [DeepFocusApp] = [
        DeepFocusApp(bundleID: "com.apple.dt.Xcode", name: "Xcode"),
        DeepFocusApp(bundleID: "com.microsoft.VSCode", name: "Visual Studio Code"),
        DeepFocusApp(bundleID: "com.apple.Terminal", name: "Terminal"),
        DeepFocusApp(bundleID: "com.apple.Notes", name: "Notes"),
        DeepFocusApp(bundleID: "com.apple.iWork.Pages", name: "Pages"),
        DeepFocusApp(bundleID: "com.apple.iWork.Numbers", name: "Numbers"),
        DeepFocusApp(bundleID: "com.apple.iWork.Keynote", name: "Keynote"),
        DeepFocusApp(bundleID: "com.apple.Preview", name: "Preview"),
        DeepFocusApp(bundleID: "com.apple.iCal", name: "Calendar"),
        DeepFocusApp(bundleID: "com.apple.reminders", name: "Reminders"),
        DeepFocusApp(bundleID: "com.microsoft.Word", name: "Microsoft Word"),
        DeepFocusApp(bundleID: "com.microsoft.Excel", name: "Microsoft Excel"),
        DeepFocusApp(bundleID: "notion.id", name: "Notion"),
        DeepFocusApp(bundleID: "md.obsidian", name: "Obsidian")
    ]

    /// System apps that are never blocked, so a session can't lock the user out.
    /// The host app's own bundle id is added by `DeepFocusPolicy`.
    public static let alwaysAllowed: Set<String> = [
        "com.apple.finder",
        "com.apple.systempreferences",
        "com.apple.ActivityMonitor",
        "com.apple.loginwindow",
        "com.apple.SecurityAgent",
        "com.apple.Spotlight",
        "com.apple.dock",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui",
        "com.apple.systemuiserver",
        "com.apple.WindowManager",
        "com.apple.screenshot.launcher",
        "com.apple.screencaptureui",
        "com.apple.coreservices.uiagent",
        "com.apple.UserNotificationCenter",
        "com.apple.tcc.AuthorizationPromptService",
        "com.apple.AccessibilityUIServer",
        "com.apple.TextInputMenuAgent",
        "com.apple.TextInputSwitcher",
        "com.apple.CharacterPaletteIM",
        "com.apple.PAH-Container"
    ]

    /// Bundle id prefixes that are always allowed (input methods).
    public static let alwaysAllowedPrefixes: [String] = [
        "com.apple.inputmethod."
    ]
}

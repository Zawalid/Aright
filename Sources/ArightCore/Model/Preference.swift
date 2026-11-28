public enum AppPreference: String, Codable, Sendable, CaseIterable {
    case tall, small, either, ignore
}

/// What an app prefers before the person has said anything.
public enum DefaultPreferences {
    private static let small: Set<String> = [
        "com.apple.finder", "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty",
        "dev.warp.Warp-Stable", "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm", "com.apple.Notes",
        "com.apple.calculator",
    ]

    private static let tall: Set<String> = [
        "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "company.thebrowser.Browser",
        "com.brave.Browser", "com.microsoft.edgemac", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
        "app.zen-browser.zen", "com.kagi.kagimacOS",
    ]

    public static func guess(bundleID: String) -> AppPreference {
        if small.contains(bundleID) { return .small }
        if tall.contains(bundleID) { return .tall }
        return .either
    }
}

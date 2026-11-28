/// What sort of app this is, for a seat that asks for any of a sort.
public enum AppKind: String, Codable, Sendable, CaseIterable {
    case browser, editor, aiChat, terminal, filesAndNotes

    private static let known: [AppKind: Set<String>] = [
        .browser: [
            "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "company.thebrowser.Browser",
            "com.brave.Browser", "com.microsoft.edgemac", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
            "app.zen-browser.zen", "com.kagi.kagimacOS",
        ],
        .editor: [
            "com.microsoft.VSCode", "com.apple.dt.Xcode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed",
            "com.sublimetext.4", "com.jetbrains.intellij", "com.google.android.studio",
        ],
        .aiChat: ["com.anthropic.claudefordesktop", "com.openai.chat", "ai.perplexity.mac"],
        .terminal: [
            "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
            "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm",
        ],
        .filesAndNotes: ["com.apple.finder", "com.apple.Notes", "md.obsidian", "notion.id"],
    ]

    public static func guess(bundleID: String) -> AppKind? {
        allCases.first { known[$0]?.contains(bundleID) == true }
    }
}

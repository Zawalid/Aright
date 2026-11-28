import Testing

@testable import ArightCore

@Test func startingGuesses() {
    for bundle in [
        "com.apple.finder", "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty",
        "dev.warp.Warp-Stable", "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm", "com.apple.Notes",
        "com.apple.calculator",
    ] {
        #expect(DefaultPreferences.guess(bundleID: bundle) == .small, "\(bundle)")
    }
    for bundle in [
        "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "company.thebrowser.Browser",
        "com.brave.Browser", "com.microsoft.edgemac", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
        "app.zen-browser.zen", "com.kagi.kagimacOS",
    ] {
        #expect(DefaultPreferences.guess(bundleID: bundle) == .tall, "\(bundle)")
    }
    #expect(DefaultPreferences.guess(bundleID: "com.example.unknown") == .either)
}

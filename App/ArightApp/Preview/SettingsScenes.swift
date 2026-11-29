import ArightCore
import SwiftUI

/// The Apps and Settings pages with sample choices.
extension PreviewCatalog {
    static var settings: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let window = { (id: String, page: Page, content: AnyView) in
            PreviewScene.page(id, page) { content }
        }
        let row = {
            (bundle: String, name: String, preference: AppPreference, kind: AppKind?, open: Bool, changed: Bool) in
            AppRow(
                bundleID: bundle, name: name, preference: preference, kind: kind, isOpen: open, isChanged: changed)
        }
        let rows = [
            row("com.google.Chrome", "Chrome", .tall, .browser, true, false),
            row("com.anthropic.claudefordesktop", "Claude", .either, .aiChat, true, false),
            row("com.apple.finder", "Finder", .small, .filesAndNotes, true, false),
            row("com.apple.Terminal", "Terminal", .small, .terminal, true, false),
            row("net.whatsapp.WhatsApp", "WhatsApp", .small, nil, true, true),
            row("com.apple.Notes", "Notes", .either, .filesAndNotes, false, true),
            row("com.apple.systempreferences", "System Settings", .ignore, nil, false, true),
        ]
        let key = { (code: UInt32, modifiers: Modifiers) in Shortcut(keyCode: code, modifiers: modifiers) }
        let shape = UUID()
        var settings = SettingsScreen()
        settings.shortcuts = [
            .init(action: .arrange, title: "Arrange", shortcut: key(0, [.control, .option])),
            .init(action: .putBack, title: "Put back", shortcut: key(0, [.control, .option, .shift])),
            .init(action: .draw, title: "Draw a shape", shortcut: key(2, [.control, .option])),
            .init(action: .shape(shape), title: "Desk", shortcut: key(2, [.control, .command])),
            .init(action: .shape(UUID()), title: "Writing", shortcut: nil),
        ]
        var listening = settings
        listening.listening = .shape(shape)
        listening.refusal = Branding.Copy.shortcutRefusal(.usedBy(.draw), name: { _ in "Draw a shape" })
        var blocked = settings
        blocked.allowed = false
        blocked.opensAtLogin = false
        blocked.loginNote = Branding.Copy.loginNeedsApplications
        let many =
            rows + [
                row("com.microsoft.VSCode", "Visual Studio Code", .either, .editor, false, false),
                row("com.apple.Safari", "Safari", .either, .browser, false, false),
                row("com.spotify.client", "Spotify", .either, nil, false, false),
            ]
        return [
            PreviewScene.page("apps-minimum", .apps, size: MainWindowShell.minimum) {
                AppsPage(rows: many, icons: icons)
            },
            PreviewScene.page("settings-minimum", .settings, size: MainWindowShell.minimum) {
                SettingsPage(state: settings)
            },
            window("apps", .apps, AnyView(AppsPage(rows: rows, icons: icons))),
            window("settings", .settings, AnyView(SettingsPage(state: settings))),
            window("settings-recording", .settings, AnyView(SettingsPage(state: listening))),
            window("settings-blocked", .settings, AnyView(SettingsPage(state: blocked))),
        ]
    }
}

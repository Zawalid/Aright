import ArightCore
import SwiftUI

/// What an Apps scene shows besides its rows.
private struct AppsMore {
    var screens: [String] = []
    var shapes: [UserShape] = []
    var pictured: UUID?
    var query = ""
    var picked: [String] = []
}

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
                bundleID: bundle, name: name, preference: preference, kind: kind, isOpen: open, isChanged: changed,
                windows: open ? 2 : 0)
        }
        let used = AppRow(
            bundleID: "com.google.Chrome", name: "Chrome", preference: .tall, kind: .browser, isOpen: true,
            isChanged: true, windows: 3, smallest: CGSize(width: 500, height: 375),
            uses: [.shape(UUID(), "Desk"), .layout(UUID(), "Shipping"), .automation(UUID(), "Calls")])
        let apps = {
            (id: String, rows: [AppRow], shown: Int, inUse: Bool, size: CGSize, more: AppsMore) in
            let current = rows.indices.contains(shown) ? rows[shown] : nil
            let listed = more.query.isEmpty ? rows : rows.filter { $0.name.localizedStandardContains(more.query) }
            let several = rows.filter { more.picked.contains($0.bundleID) }
            return PreviewScene.page(
                id, .apps, size: size,
                children: AnyView(
                    AppsSidebar(
                        rows: listed, shown: current?.bundleID, icons: icons, picked: more.picked, query: more.query,
                        total: rows.count))
            ) {
                AppsPage(
                    row: current, icons: icons, inUse: inUse, several: several, screens: more.screens,
                    shapes: more.shapes, pictured: more.pictured)
            }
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
        let desk = UserShape(
            id: UUID(), name: "Desk",
            partition: Partition(seats: [
                CGRect(x: 0, y: 0, width: 0.56, height: 1), CGRect(x: 0.56, y: 0, width: 0.44, height: 0.64),
                CGRect(x: 0.56, y: 0.64, width: 0.22, height: 0.36),
                CGRect(x: 0.78, y: 0.64, width: 0.22, height: 0.36),
            ]) ?? .whole,
            rules: [.inUse, .next, .next, .empty], inCycle: true, orientation: .landscape)
        var plain = AppsMore()
        plain.shapes = [desk]
        plain.screens = ["Built-in Display", "Studio Display"]
        var pictured = plain
        pictured.pictured = desk.id
        var searching = plain
        searching.query = "s"
        var nothing = plain
        nothing.query = "zzz"
        var picked = plain
        picked.picked = ["com.apple.finder", "com.apple.Terminal", "net.whatsapp.WhatsApp"]
        var crowd = plain
        let lots = many + (1...14).map { row("example.app\($0)", "App \($0)", .either, nil, false, false) }
        crowd.picked = lots.map(\.bundleID)
        var oneScreen = AppsMore()
        oneScreen.screens = ["Built-in Display"]
        let kept = AppRow(
            bundleID: "com.apple.finder", name: "Finder", preference: .small, kind: .filesAndNotes, isOpen: true,
            isChanged: true, windows: 2, home: "Studio Display")
        let away = AppRow(
            bundleID: "com.apple.finder", name: "Finder", preference: .small, kind: .filesAndNotes, isOpen: true,
            isChanged: true, windows: 2, home: "Meeting room TV")
        return [
            apps("apps-minimum", [used] + many.dropFirst(), 0, false, MainWindowShell.minimum, plain),
            apps("apps-small", rows, 3, false, MainWindowShell.size, oneScreen),
            apps("apps-either", rows, 1, false, MainWindowShell.size, plain),
            apps("apps-in-use", rows, 1, true, MainWindowShell.size, plain),
            apps("apps-ignored", rows, 6, false, MainWindowShell.size, plain),
            apps("apps-empty", [], 0, false, MainWindowShell.size, AppsMore()),
            apps("apps-shape", rows, 3, false, MainWindowShell.size, pictured),
            apps("apps-shape-minimum", [used] + many.dropFirst(), 0, true, MainWindowShell.minimum, pictured),
            apps("apps-shape-ignored", rows, 6, false, MainWindowShell.size, pictured),
            apps("apps-screen", many.map { $0.id == kept.id ? kept : $0 }, 2, false, MainWindowShell.size, plain),
            apps(
                "apps-screen-away", rows.map { $0.id == away.id ? away : $0 }, 2, false, MainWindowShell.size, oneScreen
            ),
            apps("apps-search", many, 1, false, MainWindowShell.size, searching),
            apps("apps-search-nothing", many, 1, false, MainWindowShell.size, nothing),
            apps("apps-several", many, 2, false, MainWindowShell.size, picked),
            apps("apps-several-minimum", lots, 0, false, MainWindowShell.minimum, crowd),
            PreviewScene.page("settings-minimum", .settings, size: MainWindowShell.minimum) {
                SettingsPage(state: settings)
            },
            apps("apps", [used] + rows.dropFirst(), 0, false, MainWindowShell.size, plain),
            window("settings", .settings, AnyView(SettingsPage(state: settings))),
            window("settings-recording", .settings, AnyView(SettingsPage(state: listening))),
            window("settings-blocked", .settings, AnyView(SettingsPage(state: blocked))),
        ]
    }
}

import ArightCore
import SwiftUI

/// What an Apps scene shows besides its rows.
private struct AppsMore {
    var screens: [String] = []
    var shapes: [UserShape] = []
    var pictured: UUID?
    var query = ""
    var picked: [String] = []
    /// With the sidebar as wide as it goes.
    var wide = false
}

/// The Apps and Settings pages with sample choices.
extension PreviewCatalog {
    static var settings: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let general = { (id: String, part: GeneralSection, state: SettingsScreen, size: CGSize) in
            let troubled: Set<GeneralSection> = state.allowed ? [] : [.keys, .mac]
            return PreviewScene.page(
                id, .settings, size: size, list: AnyView(SettingsSidebar(section: part, troubled: troubled))
            ) { SettingsPage(state: state, section: part) }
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
                list: AnyView(
                    AppsSidebar(
                        rows: listed, shown: current?.bundleID, icons: icons, picked: more.picked, query: more.query,
                        total: rows.count)),
                setUp: { if more.wide { $0.setWidth(SidebarModel.widths.upperBound) } },
                content: {
                    AppsPage(
                        row: current, icons: icons, inUse: inUse, several: several, screens: more.screens,
                        shapes: more.shapes, pictured: more.pictured)
                })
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
        let box = { (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) in CGRect(x: x, y: y, width: w, height: h) }
        settings.sample = [
            box(0.003, 0.004, 0.683, 0.992), box(0.689, 0.004, 0.308, 0.328), box(0.689, 0.336, 0.308, 0.328),
            box(0.689, 0.668, 0.308, 0.328),
        ]
        settings.version = "0.1.0"
        settings.shapes = 2
        settings.layouts = 3
        settings.automations = 5
        let usual = settings
        var changed = settings
        changed.gap = 20
        changed.windowsPerScreen = 6
        changed.showsMap = false
        changed.isUsualArranging = false
        changed.sample = [
            box(0.014, 0.022, 0.479, 0.956), box(0.507, 0.022, 0.233, 0.304), box(0.754, 0.022, 0.233, 0.304),
            box(0.507, 0.348, 0.233, 0.304), box(0.754, 0.348, 0.233, 0.304), box(0.507, 0.674, 0.48, 0.304),
        ]
        settings.hasUsualKeys = false
        var asking = usual
        asking.pendingBackup = "Made 2 Dec 2026 at 09:41: 2 shapes, 3 layouts and 5 automations."
        var commands = asking
        commands.pendingCommands = ["open -a Simulator", "shortcuts://run-shortcut?name=Quiet"]
        var restored = usual
        restored.backupMessage = Branding.Copy.backupSays(.restored)
        restored.canUndoRestore = true
        var refused = usual
        refused.backupMessage = Branding.Copy.backupSays(.refused(.unreadable))
        refused.backupFailed = true
        var listening = settings
        listening.listening = .shape(shape)
        listening.refusal = Branding.Copy.shortcutRefusal(.usedBy(.draw), name: { _ in "Draw a shape" })
        var blocked = settings
        blocked.allowed = false
        blocked.shortcuts[0] = .init(
            action: .arrange, title: "Arrange", shortcut: key(0, [.control, .option]), isTaken: true)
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
        var opaque = usual
        opaque.surface = .solid
        var held = usual
        held.reducesTransparency = true
        var widest = AppsMore()
        widest.wide = true
        var updating = usual
        updating.canUpdate = true
        updating.checksUpdates = true
        return [
            apps("apps-wide-minimum", [used] + many.dropFirst(), 0, false, MainWindowShell.minimum, widest),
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
            general("settings-minimum", .arranging, usual, MainWindowShell.minimum),
            apps("apps", [used] + rows.dropFirst(), 0, false, MainWindowShell.size, plain),
            general("settings", .arranging, usual, MainWindowShell.size),
            general("settings-changed", .arranging, changed, MainWindowShell.size),
            general("settings-keys", .keys, settings, MainWindowShell.size),
            general("settings-keys-minimum", .keys, blocked, MainWindowShell.minimum),
            general("settings-recording", .keys, listening, MainWindowShell.size),
            general("settings-mac", .mac, usual, MainWindowShell.size),
            general("settings-mac-minimum", .mac, blocked, MainWindowShell.minimum),
            general("settings-mac-updates", .mac, updating, MainWindowShell.size),
            general("settings-mac-solid", .mac, opaque, MainWindowShell.size).solid(as: "settings-mac-solid"),
            general("settings-mac-reduced", .mac, held, MainWindowShell.minimum).solid(as: "settings-mac-reduced"),
            apps("apps", [used] + rows.dropFirst(), 0, false, MainWindowShell.size, plain).solid(as: "apps-solid"),
            general("settings-about", .about, usual, MainWindowShell.size),
            general("settings-about-minimum", .about, usual, MainWindowShell.minimum),
            general("settings-restore", .about, asking, MainWindowShell.minimum),
            general("settings-restore-commands", .about, commands, MainWindowShell.minimum),
            general("settings-restored", .about, restored, MainWindowShell.size),
            general("settings-restore-refused", .about, refused, MainWindowShell.size),
        ]
    }
}

import ArightCore
import SwiftUI

/// The Layouts page and the menu with layouts, drawn with sample setups for approval.
extension PreviewCatalog {
    static var layouts: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let samples = LayoutSamples()
        let page = { (id: String, state: LayoutsScreen, ui: LayoutsUI) in
            PreviewScene(id, width: MainWindowShell.size.width, height: MainWindowShell.size.height) {
                PreviewShell {
                    HStack(spacing: 0) {
                        PageSidebar(selection: .layouts)
                        LayoutsPage(state: state, icons: icons, ui: ui)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }
            }
        }
        var editing = samples.screen
        editing.open = samples.shipping.id
        var choosing = LayoutsUI()
        choosing.seat = 1
        var typing = LayoutsUI()
        typing.typing = .command
        var waiting = editing
        waiting.layouts[0].approved = []
        var importing = samples.screen
        importing.importing = ImportPlan(layouts: [samples.shipping, samples.writing])
        var plain = samples.screen
        plain.importing = ImportPlan(layouts: [samples.writing])
        var recording = LayoutsPage(state: editing, icons: icons)
        recording.shortcut = ShortcutEntry(listening: true, note: Branding.Copy.shortcutRefusal(.reserved) { _ in "" })
        var deleted = samples.screen
        deleted.deleted = samples.writing
        var failed = samples.screen
        failed.message = .cannotSave(.notStraightCuts)
        let recorded = PreviewScene(
            "layouts-recording", width: MainWindowShell.size.width, height: MainWindowShell.size.height
        ) {
            PreviewShell {
                HStack(spacing: 0) {
                    PageSidebar(selection: .layouts)
                    recording.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        let menu = PreviewScene("menu-layouts", width: 332, height: 500) {
            MenuPanelView(
                state: PreviewStates.make(seats: 3, waiting: 2), layouts: samples.menu,
                drawKeys: ["⌃", "⌥", "D"]
            )
            .padding(16)
        }
        return [
            page("layouts-empty", LayoutsScreen(current: samples.shipping, apps: samples.screen.apps), LayoutsUI()),
            page("layouts-empty-no-windows", LayoutsScreen(), LayoutsUI()),
            page("layouts", samples.screen, LayoutsUI()),
            page("layouts-editing", editing, LayoutsUI()),
            page("layouts-seat", editing, choosing),
            page("layouts-command", waiting, typing),
            page("layouts-import", importing, LayoutsUI()),
            page("layouts-import-plain", plain, LayoutsUI()),
            recorded,
            page("layouts-deleted", deleted, LayoutsUI()),
            page("layouts-cannot-save", failed, LayoutsUI()),
            menu,
        ]
    }
}

@MainActor
private struct LayoutSamples {
    private static let claude = "com.anthropic.claudefordesktop"
    private static let chrome = "com.google.Chrome"
    private static let finder = "com.apple.finder"
    private static let terminal = "com.apple.Terminal"
    private static let notes = "com.apple.Notes"
    private static let chat = "net.whatsapp.WhatsApp"

    let shipping: Layout
    let writing: Layout
    let screen: LayoutsScreen
    let menu: [MenuLayout]

    init() {
        let rect = { (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) in CGRect(x: x, y: y, width: w, height: h) }
        let make = { (name: String, seats: [CGRect], apps: [String?], items: [OpenItem], hides: Bool) in
            Layout(
                id: UUID(), name: name, partition: Partition(seats: seats) ?? .whole, seats: apps,
                screenName: "Built-in Retina Display", items: items, hidesOthers: hides,
                kept: hides ? [Self.finder] : [],
                approved: [.command("cd ~/Projects/site && npm run dev"), .file("~/Documents/draft.md")])
        }
        let web = URL(string: "https://github.com/pulls").map { [OpenItem.web($0)] } ?? []
        shipping = make(
            "Shipping",
            [rect(0, 0, 0.62, 1), rect(0.62, 0, 0.38, 0.55), rect(0.62, 0.55, 0.38, 0.45)],
            [Self.claude, Self.chrome, Self.terminal],
            [.folder("~/Projects/site")] + web + [.command("cd ~/Projects/site && npm run dev")], true)
        writing = make(
            "Writing", [rect(0, 0, 0.25, 1), rect(0.25, 0, 0.5, 1), rect(0.75, 0, 0.25, 1)],
            [Self.finder, Self.notes, nil], [.file("~/Documents/draft.md")], false)
        let calls = make("Calls", [rect(0, 0, 0.5, 1), rect(0.5, 0, 0.5, 1)], [Self.chat, Self.notes], [], false)
        let review = make(
            "Review",
            [rect(0, 0, 0.5, 0.5), rect(0.5, 0, 0.5, 0.5), rect(0, 0.5, 0.5, 0.5), rect(0.5, 0.5, 0.5, 0.5)],
            [Self.chrome, Self.claude, Self.terminal, Self.finder], web, false)
        let keys = [
            shipping.id: Shortcut(keyCode: 1, modifiers: [.control, .option]),
            writing.id: Shortcut(keyCode: 13, modifiers: [.control, .option]),
        ]
        var screen = LayoutsScreen(layouts: [shipping, writing, calls, review], current: shipping, shortcuts: keys)
        screen.apps = [
            (Self.claude, "Claude"), (Self.chrome, "Chrome"), (Self.finder, "Finder"), (Self.terminal, "Terminal"),
            (Self.notes, "Notes"), (Self.chat, "WhatsApp"),
        ].map { SeatApp(bundleID: $0.0, name: $0.1) }
        self.screen = screen
        menu = [shipping, writing, calls].map {
            MenuLayout(id: $0.id, name: $0.name, seats: $0.partition.seats, keys: keys[$0.id]?.display ?? [])
        }
    }
}

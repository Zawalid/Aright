import ArightCore
import SwiftUI

/// The Layouts page and the menu with layouts, drawn with sample setups for approval.
extension PreviewCatalog {
    static var layouts: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let samples = LayoutSamples()
        let page = { (id: String, state: LayoutsScreen, ui: LayoutsUI) in
            PreviewScene.page(
                id, .layouts, children: AnyView(LayoutsSidebar(state: state, edit: { _ in }, save: {}))
            ) { LayoutsPage(state: state, icons: icons, ui: ui) }
        }
        var editing = samples.screen
        editing.open = samples.shipping.id
        editing.editor = LayoutSamples.editor(samples.shipping)
        editing.present = ["com.anthropic.claudefordesktop", "com.google.Chrome"]
        editing.forecast = samples.forecast(open: ["com.anthropic.claudefordesktop", "com.google.Chrome", "a.mail"])
        var opened = editing
        opened.opened[samples.shipping.id] = LayoutReport(
            map: nil, missing: [.app("com.apple.Terminal")], tooLarge: ["com.google.Chrome"])
        opened.undoable = samples.shipping.id
        var shown = editing
        shown.layouts[0].shows = [0: .folder("~/Projects/site"), 2: .folder("~/Projects/api")]
        shown.editor = LayoutSamples.editor(shown.layouts[0])
        shown.screens = [samples.shipping.screenName, "Studio Display"]
        var boxChosen = LayoutsUI()
        boxChosen.seat = 0
        var retyping = LayoutsUI()
        retyping.typing = .command
        retyping.changing = 2
        retyping.text = "cd ~/Projects/site && npm run dev"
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
        let held = recording
        let recorded = PreviewScene.page(
            "layouts-recording", .layouts, children: AnyView(LayoutsSidebar(state: editing, edit: { _ in }, save: {}))
        ) { held }
        let minimum = PreviewScene.page(
            "layouts-minimum", .layouts, size: MainWindowShell.minimum,
            children: AnyView(LayoutsSidebar(state: editing, edit: { _ in }, save: {}))
        ) {
            LayoutsPage(state: editing, icons: icons)
        }
        let menu = PreviewScene("menu-layouts", width: 332, height: 500) {
            MenuPanelView(
                state: PreviewStates.make(seats: 3, waiting: 2), layouts: samples.menu,
                drawKeys: ["⌃", "⌥", "D"]
            )
            .padding(16)
        }
        var crowded = editing
        crowded.layouts[0].kept = [
            "com.apple.finder", "com.apple.Notes", "com.apple.Terminal", "com.google.Chrome",
            "net.whatsapp.WhatsApp", "com.apple.systempreferences", "com.anthropic.claudefordesktop", "a.b", "c.d",
        ]
        return [
            PreviewScene.page(
                "layouts-crowded", .layouts, size: MainWindowShell.minimum,
                children: AnyView(LayoutsSidebar(state: crowded, edit: { _ in }, save: {}))
            ) {
                LayoutsPage(state: crowded, icons: icons)
            },
            page("layouts-empty", LayoutsScreen(current: samples.shipping, apps: samples.screen.apps), LayoutsUI()),
            page("layouts-empty-no-windows", LayoutsScreen(), LayoutsUI()),
            page("layouts", samples.screen, LayoutsUI()),
            page("layouts-editing", editing, LayoutsUI()),
            page("layouts-opened", opened, LayoutsUI()),
            page("layouts-retyping", editing, retyping),
            page("layouts-box", shown, boxChosen),
            page("layouts-boxes", shown, LayoutsUI()),
            page("layouts-seat", editing, choosing),
            page("layouts-command", waiting, typing),
            page("layouts-import", importing, LayoutsUI()),
            page("layouts-import-plain", plain, LayoutsUI()),
            recorded,
            minimum,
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

    /// What opening the first sample would do. Its folder is one every Mac has, so that it is not called missing.
    func forecast(open: [String]) -> LayoutForecast {
        var layout = shipping
        layout.items = [.folder("~")] + shipping.items.dropFirst()
        return LayoutForecast(layout, open: open) { _ in nil }
    }

    /// The boxes of a layout as the model keeps them.
    static func editor(_ layout: Layout) -> ShapeEditor {
        ShapeEditor(
            shape: UserShape(
                id: layout.id, name: layout.name, partition: layout.partition,
                rules: layout.seats.enumerated().map { box, app in
                    guard let app else { return .empty }
                    return layout.shows[box].map { .opening(app, $0) } ?? .app(app, orNext: false)
                }, inCycle: false,
                orientation: .landscape))
    }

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
        var screen = LayoutsScreen(
            layouts: [shipping, writing, calls, review], open: shipping.id, current: shipping, shortcuts: keys)
        screen.apps = [
            (Self.claude, "Claude"), (Self.chrome, "Chrome"), (Self.finder, "Finder"), (Self.terminal, "Terminal"),
            (Self.notes, "Notes"), (Self.chat, "WhatsApp"),
        ].map { SeatApp(bundleID: $0.0, name: $0.1) }
        screen.editor = Self.editor(shipping)
        screen.present = [Self.claude, Self.chrome]
        self.screen = screen
        menu = [shipping, writing, calls].map {
            MenuLayout(id: $0.id, name: $0.name, seats: $0.partition.seats, keys: keys[$0.id]?.display ?? [])
        }
    }
}

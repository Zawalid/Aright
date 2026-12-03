import ArightCore
import SwiftUI

/// The Automations page and the first run, drawn with samples for approval.
extension PreviewCatalog {
    static var automations: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let samples = AutomationSamples()
        let page = { (id: String, state: AutomationsScreen, ui: AutomationsUI) in
            PreviewScene.page(
                id, .automations,
                children: AnyView(
                    AutomationsSidebar(
                        state: state, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in }))
            ) { AutomationsPage(state: state, icons: icons, ui: ui) }
        }
        var empty = samples.screen
        empty.automations = []
        var adding = samples.screen
        adding.automations = [samples.fresh, samples.morning]
        var menu = AutomationsUI()
        menu.adding = samples.fresh.id
        var gone = samples.screen
        gone.automations = [samples.call]
        gone.layouts = []
        gone.outputs = [gone.outputs[0]]
        var calling = samples.screen
        calling.automations = [samples.morning, samples.call]
        calling.selected = samples.call.id
        var typing = AutomationsUI()
        typing.typing = AutomationsUI.Typing(automation: samples.screen.automations[0].id, entry: .command)
        var again = AutomationsUI()
        again.typing = AutomationsUI.Typing(
            automation: samples.morning.id, entry: .page, index: 0, text: "https://github.com/pulls")
        var mornings = samples.screen
        mornings.automations = [samples.call, samples.morning]
        mornings.selected = samples.morning.id
        var crowded = samples.screen
        var busy = samples.call
        busy.steps[1] = .hideOthers(
            kept: [
                "com.apple.finder", "com.apple.Notes", "com.apple.Terminal", "com.google.Chrome",
                "net.whatsapp.WhatsApp", "com.apple.systempreferences", "a.b", "c.d", "e.f",
            ])
        crowded.automations = [busy]
        var only = samples.screen
        var picky = samples.morning
        picky.isOn = true
        picky.trigger = .wake
        picky.conditions = [
            .days([2, 3, 4, 5, 6]), .hours(from: 9 * 60, to: 18 * 60), .screen("Studio Display", connected: true),
            .app("us.zoom.xos", open: false),
        ]
        only.automations = [picky, samples.call]
        only.selected = picky.id
        only.history = [picky.id: [RunRecord(date: Date(timeIntervalSinceNow: -600), result: .heldBack)]]
        var linked = samples.screen
        var opened = samples.keys
        opened.trigger = .link
        linked.automations = [opened]
        var arriving = samples.screen
        var theirs = picky
        theirs.name = "Their morning"
        theirs.conditions = [.days([2, 3, 4, 5, 6])]
        theirs.steps = samples.keys.steps
        arriving.incoming = SharedAutomation(automation: theirs, layouts: [], shapes: [])
        var running = arriving
        theirs.steps += [.open(.command("cd ~/work/shop && npm run dev")), .hideOthers(kept: [])]
        running.incoming = SharedAutomation(automation: theirs, layouts: [], shapes: [])
        let small = { (id: String, state: AutomationsScreen) in
            PreviewScene.page(
                id, .automations, size: MainWindowShell.minimum,
                children: AnyView(
                    AutomationsSidebar(state: state, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in })
                )
            ) { AutomationsPage(state: state, icons: icons) }
        }
        let welcome = { (id: String, step: WelcomeStep, state: CanvasState?) in
            PreviewScene(id, width: WelcomeView.size.width, height: WelcomeView.size.height) {
                PreviewShell {
                    WelcomeView(step: step, state: state, icons: icons, putBackKeys: ["⌃", "⌥", "⇧", "A"])
                }
            }
        }
        var keyed = samples.screen
        keyed.automations = [samples.keys, samples.morning]
        keyed.shortcuts = [samples.keys.id: Shortcut(keyCode: 40, modifiers: [.control, .option])]
        keyed.tried = samples.keys.id
        var unkeyed = keyed
        unkeyed.shortcuts = [:]
        unkeyed.tried = nil
        var unplugged = samples.screen
        unplugged.automations = [samples.unplugged]
        return [
            page("automations-empty", empty, AutomationsUI()),
            page("automations-keys", keyed, AutomationsUI()),
            page("automations-unkeyed", unkeyed, AutomationsUI()),
            page("automations-unplugged", unplugged, AutomationsUI()),
            PreviewScene.page(
                "automations-empty-minimum", .automations, size: MainWindowShell.minimum,
                children: AnyView(
                    AutomationsSidebar(state: empty, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in })
                )
            ) { AutomationsPage(state: empty, icons: icons) },
            PreviewScene.page(
                "automations-keys-minimum", .automations, size: MainWindowShell.minimum,
                children: AnyView(
                    AutomationsSidebar(state: keyed, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in })
                )
            ) { AutomationsPage(state: keyed, icons: icons) },
            PreviewScene.page(
                "automations-crowded", .automations, size: MainWindowShell.minimum,
                children: AnyView(
                    AutomationsSidebar(
                        state: crowded, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in }))
            ) {
                AutomationsPage(state: crowded, icons: icons)
            },
            page("automations", samples.screen, AutomationsUI()),
            page("automations-adding", adding, menu),
            page("automations-gone", gone, AutomationsUI()),
            page("automations-call", calling, AutomationsUI()),
            page("automations-typing", samples.screen, typing),
            page("automations-retyping", mornings, again),
            PreviewScene.page(
                "automations-minimum", .automations, size: MainWindowShell.minimum,
                children: AnyView(
                    AutomationsSidebar(
                        state: calling, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in }))
            ) {
                AutomationsPage(state: calling, icons: icons)
            },
            page("automations-only-if", only, AutomationsUI()),
            small("automations-only-if-minimum", only),
            page("automations-link", linked, AutomationsUI()),
            small("automations-link-minimum", linked),
            page("automations-incoming", arriving, AutomationsUI()),
            small("automations-incoming-commands", running),
            welcome("welcome-permission", .permission, nil),
            welcome("welcome-press", .firstPress, PreviewStates.make(seats: 3)),
            welcome("welcome-no-windows", .firstPress, PreviewStates.make(seats: 0)),
            welcome("welcome-done", .done, nil),
        ]
    }
}

@MainActor
private struct AutomationSamples {
    let screen: AutomationsScreen
    let morning: Automation
    let call: Automation
    let fresh: Automation
    let keys: Automation
    let unplugged: Automation

    init() {
        let boxes = [
            CGRect(x: 0, y: 0, width: 0.62, height: 1), CGRect(x: 0.62, y: 0, width: 0.38, height: 0.55),
            CGRect(x: 0.62, y: 0.55, width: 0.38, height: 0.45),
        ]
        let layout = Layout(
            id: UUID(), name: "Shipping", partition: Partition(seats: boxes) ?? .whole,
            seats: ["com.google.Chrome", "com.apple.Notes", "com.apple.finder"], screenName: "Built-in")
        let zoom = "us.zoom.xos"
        let make = { (name: String, on: Bool, trigger: Trigger, steps: [AutomationStep], back: Bool) in
            Automation(id: UUID(), name: name, isOn: on, trigger: trigger, steps: steps, putsBack: back)
        }
        let desk = make(
            "At the desk", true, .display("Studio Display"),
            [.layout(layout.id), .sound(uid: "studio", name: "Studio Display Speakers")], true)
        call = make(
            "Calls", true, .appOpens(zoom),
            [
                .layout(layout.id), .hideOthers(kept: ["com.apple.Notes", "com.apple.finder"]),
                .sound(uid: "studio", name: "Studio Display Speakers"),
            ], true)
        let site = URL(string: "https://github.com/pulls").map { [AutomationStep.open(.web($0))] } ?? []
        morning = make(
            "Morning", false, .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3, 4, 5, 6])), site, false)
        fresh = make("Automation", false, .appOpens("com.google.Chrome"), [], false)
        keys = make(
            "Focus", true, .shortcut,
            [.open(.app("com.apple.Notes")), .wait(seconds: 3), .layout(layout.id)], false)
        unplugged = make(
            "On the move", true, .displayGone("Studio Display"),
            [.layout(layout.id), .sound(uid: "built-in", name: "MacBook Speakers")], false)
        var screen = AutomationsScreen(
            automations: [desk, morning], layouts: [layout],
            displays: ["Built-in Retina Display", "Studio Display"],
            outputs: [
                SoundOutput(uid: "built-in", name: "MacBook Speakers"),
                SoundOutput(uid: "studio", name: "Studio Display Speakers"),
            ])
        screen.apps = [
            ("com.google.Chrome", "Chrome"), (zoom, "Zoom"), ("com.apple.Notes", "Notes"),
            ("com.apple.finder", "Finder"),
        ].map { SeatApp(bundleID: $0.0, name: $0.1) }
        screen.history = [
            desk.id: [
                RunRecord(date: Date(timeIntervalSinceNow: -3600), result: .ran),
                RunRecord(date: Date(timeIntervalSinceNow: -90000), result: .putBack),
                RunRecord(date: Date(timeIntervalSinceNow: -180000), result: .skipped(1)),
            ]
        ]
        self.screen = screen
    }
}

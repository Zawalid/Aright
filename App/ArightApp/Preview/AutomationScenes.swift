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
        typing.typing = AutomationsUI.Typing(automation: samples.screen.automations[0].id, kind: .command)
        var crowded = samples.screen
        var busy = samples.call
        busy.steps[1] = .hideOthers(
            kept: [
                "com.apple.finder", "com.apple.Notes", "com.apple.Terminal", "com.google.Chrome",
                "net.whatsapp.WhatsApp", "com.apple.systempreferences", "a.b", "c.d", "e.f",
            ])
        crowded.automations = [busy]
        let welcome = { (id: String, step: WelcomeStep, state: CanvasState?) in
            PreviewScene(id, width: WelcomeView.size.width, height: WelcomeView.size.height) {
                PreviewShell {
                    WelcomeView(step: step, state: state, icons: icons, putBackKeys: ["⌃", "⌥", "⇧", "A"])
                }
            }
        }
        return [
            page("automations-empty", empty, AutomationsUI()),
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
            PreviewScene.page(
                "automations-minimum", .automations, size: MainWindowShell.minimum,
                children: AnyView(
                    AutomationsSidebar(
                        state: calling, icons: icons, select: { _ in }, toggle: { _ in }, create: { _ in }))
            ) {
                AutomationsPage(state: calling, icons: icons)
            },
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

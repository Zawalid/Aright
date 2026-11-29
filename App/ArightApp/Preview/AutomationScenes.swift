import ArightCore
import SwiftUI

/// The Automations page and the first run, drawn with samples for approval.
extension PreviewCatalog {
    static var automations: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let samples = AutomationSamples()
        let page = { (id: String, state: AutomationsScreen, ui: AutomationsUI) in
            PreviewScene(id, width: MainWindowShell.size.width, height: MainWindowShell.size.height) {
                PreviewShell {
                    HStack(spacing: 0) {
                        PageSidebar(selection: .automations, pages: Page.allCases)
                        AutomationsPage(state: state, icons: icons, ui: ui)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }
            }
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
        let welcome = { (id: String, step: WelcomeStep, state: CanvasState?) in
            PreviewScene(id, width: WelcomeView.size.width, height: WelcomeView.size.height) {
                PreviewShell {
                    WelcomeView(step: step, state: state, icons: icons, putBackKeys: ["⌃", "⌥", "⇧", "A"])
                }
            }
        }
        return [
            page("automations-empty", empty, AutomationsUI()),
            page("automations", samples.screen, AutomationsUI()),
            page("automations-adding", adding, menu),
            page("automations-gone", gone, AutomationsUI()),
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
        let layout = Layout(
            id: UUID(), name: "Shipping", partition: .whole, seats: [nil], screenName: "Built-in")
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
        self.screen = screen
    }
}

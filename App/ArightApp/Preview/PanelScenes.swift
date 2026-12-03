import ArightCore
import SwiftUI

extension PreviewCatalog {
    static var panels: [PreviewScene] {
        let menu = { (id: String, height: CGFloat, state: CanvasState) in
            MenuSamples.scene(id, height: height) { MenuSamples.panel(state) }
        }
        let full = { (id: String, state: CanvasState, ui: MenuUI) in
            MenuSamples.scene(id, height: 950) {
                MenuSamples.panel(state, layouts: 4, automations: 3, ui: ui)
            }
        }
        let map = { (id: String, width: CGFloat, count: Int, groups: Int, current: Int) in
            PreviewScene(id, width: width, height: 190) {
                MapView(map: PreviewStates.map(seats: count, groups: groups, current: current), icons: PreviewIcons())
            }
        }
        return [
            menu("menu", 560, PreviewStates.make(seats: 3, waiting: 2)),
            menu("menu-empty", 330, PreviewStates.make(seats: 0)),
            menu("menu-permission", 270, PreviewStates.make(seats: 0, trusted: false)),
            full("menu-full", PreviewStates.make(seats: 3, waiting: 2), MenuUI()),
            full("menu-peek", PreviewStates.make(seats: 3, waiting: 2), MenuUI(peek: 2)),
            full("menu-keys", PreviewStates.make(seats: 4), MenuUI(chosen: MenuGrid.Place(row: 2, column: 1))),
            MenuSamples.scene("menu-ignored", height: 570) {
                MenuSamples.panel(PreviewStates.make(seats: 2).ignoring(["Notes", "Slack"]))
            },
            MenuSamples.scene("menu-crowded", height: 1100) {
                MenuSamples.panel(PreviewStates.make(seats: 9, waiting: 4), layouts: 9, automations: 7)
            },
            MenuSamples.scene("menu-upright", height: 600) {
                MenuSamples.panel(PreviewStates.make(seats: 4, screen: PreviewStates.upright))
            },
            full("menu-solid", PreviewStates.make(seats: 3, waiting: 2), MenuUI()).solid(as: "menu-solid"),
            map("map", 480, 3, 1, 0),
            map("map-groups", 480, 4, 3, 2),
            map("map-nine", 800, 4, 2, 7),
            PreviewScene("label", width: 280, height: 80) { LabelView(text: "Nothing to arrange") },
            PreviewScene("map-note", width: 480, height: 220) {
                MapView(
                    map: PreviewStates.map(seats: 3, groups: 1, current: 0), icons: PreviewIcons.chosen(),
                    note: "At the desk: 1 step skipped. Not opened: Claude")
            },
            PreviewScene("label-long", width: 560, height: 120) {
                LabelView(
                    text: "Not opened: Claude, Chrome, site. No window here: Terminal, Finder. "
                        + "2 things wait for you to allow them")
            },
            PreviewScene("permission-window", width: PermissionView.size.width, height: PermissionView.size.height) {
                PreviewShell { PermissionView(granted: false) }
            },
            PreviewScene("permission-granted", width: PermissionView.size.width, height: PermissionView.size.height) {
                PreviewShell { PermissionView(granted: true) }
            },
        ]
    }
}

extension PreviewStates {
    /// A map of the real shapes for a number of seats; more than the shapes repeats them, to test a long row.
    static func map(seats: Int, groups: Int, current: Int) -> ShapeMap {
        let base = make(seats: seats).map
        var entries = base?.entries ?? []
        while entries.count <= current { entries += base?.entries ?? [] }
        return ShapeMap(
            entries: entries, current: current, group: min(2, groups), groups: groups, windows: [],
            apps: ["com.anthropic.claudefordesktop", "com.apple.finder", "com.google.Chrome", "com.apple.Terminal"]
                .prefix(seats).map { $0 },
            screen: builtIn.id)
    }
}

/// The menu bar panel over a desktop, as it hangs under its icon.
@MainActor
enum MenuSamples {
    static func scene<Content: View>(
        _ id: String, height: CGFloat, @ViewBuilder content: @escaping () -> Content
    ) -> PreviewScene {
        PreviewScene(id, width: MenuPanelView.width + 40, height: height) {
            ZStack(alignment: .top) {
                Wallpaper()
                // Its own height, as in the scrolling panel, rather than squeezed into the picture.
                content().fixedSize(horizontal: false, vertical: true).padding(.top, 12)
            }
        }
    }

    static func panel(
        _ state: CanvasState, layouts: Int = 0, automations: Int = 0, ui: MenuUI = MenuUI()
    ) -> MenuPanelView {
        let seats = [
            [CGRect(x: 0, y: 0, width: 0.62, height: 1), CGRect(x: 0.62, y: 0, width: 0.38, height: 1)],
            [CGRect(x: 0, y: 0, width: 0.5, height: 1), CGRect(x: 0.5, y: 0, width: 0.5, height: 1)],
            [
                CGRect(x: 0, y: 0, width: 0.34, height: 1), CGRect(x: 0.34, y: 0, width: 0.33, height: 1),
                CGRect(x: 0.67, y: 0, width: 0.33, height: 1),
            ],
        ]
        let names = ["Shipping", "Writing", "Calls", "Review", "A morning with far too long a name"]
        let triggers: [(String, Trigger)] = [
            ("At the desk", .display("Studio Display")), ("Calls", .appOpens("com.google.Chrome")),
            ("Morning", .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3, 4]))), ("Focus", .shortcut),
        ]
        return MenuPanelView(
            state: state, icons: PreviewIcons.chosen(), keys: ["⌃", "⌥", "A"],
            layouts: (0..<layouts).map {
                MenuLayout(id: UUID(), name: names[$0 % names.count], seats: seats[$0 % seats.count])
            },
            automations: (0..<automations).map { index in
                let sample = triggers[index % triggers.count]
                return Automation(
                    id: UUID(), name: sample.0, isOn: index % 3 != 2, trigger: sample.1,
                    steps: index == 2 ? [] : [.wait(seconds: 1)], putsBack: false)
            },
            drawKeys: ["⌃", "⌥", "D"], ui: ui)
    }
}

extension CanvasState {
    /// The same screen with some apps left alone.
    func ignoring(_ names: [String]) -> CanvasState {
        CanvasState(
            trusted: trusted, screens: screens, screen: screen, seats: seats, waiting: waiting, map: map,
            mainShare: mainShare, gap: gap, canPutBack: true, open: open,
            ignored: names.enumerated().map { index, name in
                ManagedWindow(
                    id: WindowID(raw: UInt32(90 + index)), bundleID: "sample.\(name)", appName: name, title: name,
                    frame: .zero)
            })
    }
}

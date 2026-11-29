import ArightCore
import SwiftUI

extension PreviewCatalog {
    static var panels: [PreviewScene] {
        let menu = { (id: String, height: CGFloat, state: CanvasState) in
            PreviewScene(id, width: 332, height: height) { MenuPanelView(state: state).padding(16) }
        }
        let map = { (id: String, width: CGFloat, count: Int, groups: Int, current: Int) in
            PreviewScene(id, width: width, height: 190) {
                MapView(map: PreviewStates.map(seats: count, groups: groups, current: current), icons: PreviewIcons())
            }
        }
        return [
            menu("menu", 300, PreviewStates.make(seats: 3, waiting: 2)),
            menu("menu-empty", 260, PreviewStates.make(seats: 0)),
            menu("menu-permission", 300, PreviewStates.make(seats: 0, trusted: false)),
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

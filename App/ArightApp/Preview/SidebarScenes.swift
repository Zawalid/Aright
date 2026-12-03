import ArightCore
import SwiftUI

/// The sample things the sidebar lists, and the sidebar's own states.
extension SidebarData {
    @MainActor
    static var sample: SidebarData {
        var data = SidebarData(
            layouts: SidebarSamples.layouts, automations: SidebarSamples.automations, shapes: SidebarSamples.shapes,
            apps: SidebarSamples.apps)
        data.starters = AutomationsScreen().starters
        data.shortcuts = [
            SidebarTarget.layout(SidebarSamples.layouts[0].id): ["⌃", "⌥", "S"],
            SidebarTarget.shape(SidebarSamples.shapes[0].id): ["⌃", "⌘", "D"],
        ]
        return data
    }

    /// The samples, with the layouts a page is drawn with.
    @MainActor
    static func showing(_ state: LayoutsScreen) -> SidebarData {
        var data = sample
        data.layouts = state.layouts
        data.shown = state.editing.map { .layout($0.id) }
        data.canSaveScreen = state.current != nil
        for (id, keys) in state.shortcuts { data.shortcuts[.layout(id)] = keys.display }
        return data
    }

    @MainActor
    static func showing(_ state: AutomationsScreen) -> SidebarData {
        var data = sample
        data.automations = state.automations
        data.starters = state.starters
        data.shown = state.editing.map { .automation($0.id) }
        for (id, keys) in state.shortcuts { data.shortcuts[.automation(id)] = keys.display }
        return data
    }

    @MainActor
    static func showing(_ state: ShapesScreen) -> SidebarData {
        var data = sample
        data.shapes = state.shapes
        data.shown = state.isChoosing ? nil : state.editor.map { .shape($0.shape.id) }
        return data
    }
}

extension PreviewCatalog {
    static var sidebar: [PreviewScene] {
        let data = SidebarData.sample
        let layout = SidebarTarget.layout(SidebarSamples.layouts[0].id)
        let other = SidebarTarget.layout(SidebarSamples.layouts[1].id)
        let automation = SidebarTarget.automation(SidebarSamples.automations[0].id)
        var shown = data
        shown.shown = layout
        var none = SidebarData()
        none.starters = data.starters
        none.canSaveScreen = false
        var many = shown
        many.layouts += (1...9).map { SidebarSamples.layout("Client work number \($0) with a long name") }
        let scene = {
            (id: String, data: SidebarData, size: CGSize, ui: SidebarUI, setUp: @escaping (SidebarModel) -> Void) in
            PreviewScene(id, width: size.width, height: size.height) {
                PreviewPage(page: .layouts, data: data, ui: ui, setUp: setUp) { Color.clear }
            }
        }
        let size = MainWindowShell.size
        return [
            scene("sidebar", shown, size, SidebarUI()) { _ in },
            scene("sidebar-hover", shown, size, SidebarUI(hovered: other)) { _ in },
            scene("sidebar-hover-automation", shown, size, SidebarUI(hovered: automation)) { _ in },
            scene("sidebar-renaming", shown, size, SidebarUI(renaming: layout, draft: "Shipping week")) { _ in },
            scene("sidebar-search", shown, size, SidebarUI()) { $0.query = "r" },
            scene("sidebar-search-nothing", shown, size, SidebarUI()) { $0.query = "zebra" },
            scene("sidebar-folded", shown, size, SidebarUI()) {
                $0.fold(.automations)
                $0.fold(.shapes)
            },
            scene("sidebar-empty", none, size, SidebarUI()) { _ in },
            scene("sidebar-hidden", shown, size, SidebarUI()) { $0.isHidden = true },
            scene("sidebar-wide", many, MainWindowShell.minimum, SidebarUI()) {
                $0.setWidth(SidebarModel.widths.upperBound)
            },
        ]
    }
}

@MainActor
private enum SidebarSamples {
    static func layout(_ name: String, _ seats: [CGRect]? = nil) -> Layout {
        let seats = seats ?? [CGRect(x: 0, y: 0, width: 0.6, height: 1), CGRect(x: 0.6, y: 0, width: 0.4, height: 1)]
        return Layout(
            id: UUID(), name: name, partition: Partition(seats: seats) ?? .whole, seats: seats.map { _ in nil },
            screenName: "Built-in")
    }

    static let layouts = [
        layout("Shipping"),
        layout(
            "Writing",
            [
                CGRect(x: 0, y: 0, width: 0.5, height: 1), CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
                CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            ]),
    ]

    static let automations = [
        Automation(
            id: UUID(), name: "Morning", isOn: true, trigger: .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3])),
            steps: [.hideOthers(kept: [])], putsBack: false),
        Automation(
            id: UUID(), name: "On a call", isOn: false, trigger: .appOpens("us.zoom.xos"),
            steps: [.hideOthers(kept: [])], putsBack: true),
    ]

    static let shapes = [
        UserShape(
            id: UUID(), name: "Wide desk",
            partition: Partition(seats: [
                CGRect(x: 0, y: 0, width: 0.25, height: 1), CGRect(x: 0.25, y: 0, width: 0.5, height: 1),
                CGRect(x: 0.75, y: 0, width: 0.25, height: 1),
            ]) ?? .whole, rules: [.next, .inUse, .next], inCycle: true, orientation: .landscape)
    ]

    static let apps = [
        AppRow(
            bundleID: "com.apple.Terminal", name: "Terminal", preference: .small, kind: nil, isOpen: true,
            isChanged: false, windows: 1),
        AppRow(
            bundleID: "com.apple.finder", name: "Finder", preference: .small, kind: nil, isOpen: true,
            isChanged: false, windows: 1),
    ]
}

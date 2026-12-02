import ArightCore
import SwiftUI

/// The stage 2 screens, drawn with fixed shapes for approval.
extension PreviewCatalog {
    static var shapes: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let editing = ShapesSamples.editing()
        let shapesPage = { (id: String, state: ShapesScreen, ui: EditorUI) in
            PreviewScene.page(
                id, .shapes, children: AnyView(ShapesSidebar(state: state, actions: ShapesActions()))
            ) { ShapesPage(state: state, icons: icons, ui: ui) }
        }
        var starting = ShapesScreen(screen: PreviewStates.builtIn, shapes: editing.shapes)
        starting.apps = editing.apps
        starting.captured = editing.shapes.first
        var hover = EditorUI()
        hover.hovered = 2
        hover.split = EditorUI.Split(seat: 2, sideBySide: true)
        var wide = EditorUI()
        wide.hovered = 0
        var guided = EditorUI()
        if let line = editing.editor?.dividers.first(where: { $0.axis == .horizontal }) {
            guided.dragged = EditorUI.Drag(line: line, at: CGPoint(x: 330, y: 200), share: 0.5)
        }
        var stroke = EditorUI()
        stroke.stroke = EditorUI.Stroke(from: CGPoint(x: 30, y: 360), to: CGPoint(x: 470, y: 384))
        var menu = EditorUI()
        menu.menu = 1
        var gone = editing
        gone.deleted = editing.shapes.last
        var upright = ShapesScreen(screen: PreviewStates.upright)
        upright.captureProblem = .notStraightCuts
        let overlay = { (id: String, step: DrawStep) in
            PreviewScene(id, width: 1200, height: 776) {
                DrawOverlayView(state: editing, step: step, icons: icons)
            }
        }
        return [
            shapesPage("shapes-start", starting, EditorUI()),
            shapesPage("shapes-start-upright", upright, EditorUI()),
            PreviewScene.page(
                "shapes-start-minimum", .shapes, size: MainWindowShell.minimum,
                children: AnyView(ShapesSidebar(state: starting, actions: ShapesActions()))
            ) { ShapesPage(state: starting, icons: icons) },
            shapesPage("shapes-other-screen", ShapesSamples.otherScreen(), EditorUI()),
            shapesPage("shapes-kept-elsewhere", ShapesSamples.keptElsewhere(), EditorUI()),
            shapesPage("shapes-editing", editing, EditorUI()),
            shapesPage("shapes-hover", editing, hover),
            shapesPage("shapes-windows", editing, EditorUI(showsWindows: true)),
            shapesPage("shapes-guide", editing, guided),
            shapesPage("shapes-hover-wide", editing, wide),
            shapesPage("shapes-drawing", editing, stroke),
            shapesPage("shapes-menu", editing, menu),
            shapesPage("shapes-deleted", gone, EditorUI()),
            PreviewScene.page(
                "shapes-minimum", .shapes, size: MainWindowShell.minimum,
                children: AnyView(ShapesSidebar(state: editing, actions: ShapesActions()))
            ) {
                ShapesPage(state: editing, icons: icons, ui: menu)
            },
            overlay("draw-overlay", .drawing),
            overlay("draw-saved", .saved),
        ]
    }
}

@MainActor
private enum ShapesSamples {
    private static func shape(_ name: String, _ seats: [CGRect], _ rules: [SeatRule]) -> UserShape {
        UserShape(
            id: UUID(), name: name, partition: Partition(seats: seats) ?? .whole, rules: rules, inCycle: true,
            orientation: .landscape)
    }

    /// An upright copy, looked at on a wide screen.
    static func otherScreen() -> ShapesScreen {
        var state = editing()
        guard let desk = state.shapes.first else { return state }
        let upright = desk.turned(id: UUID(), name: "Desk upright")
        state.shapes.append(upright)
        state.editor = ShapeEditor(shape: upright)
        return state
    }

    /// A shape kept to a monitor that is not the one in use.
    static func keptElsewhere() -> ShapesScreen {
        var state = editing()
        if var shape = state.editor?.shape {
            shape.screenName = "Studio Display"
            state.editor = ShapeEditor(shape: shape)
        }
        return state
    }

    static func editing() -> ShapesScreen {
        let rect = { (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) in CGRect(x: x, y: y, width: w, height: h) }
        let desk = shape(
            "Desk", [rect(0, 0, 0.62, 1), rect(0.62, 0, 0.38, 0.55), rect(0.62, 0.55, 0.38, 0.45)],
            [.inUse, .app("com.google.Chrome", orNext: true), .kind(.terminal, orNext: false)])
        let writing = shape(
            "Writing", [rect(0, 0, 0.25, 1), rect(0.25, 0, 0.5, 1), rect(0.75, 0, 0.25, 1)],
            [.empty, .inUse, .next])
        let review = shape("Review", [rect(0, 0, 0.5, 1), rect(0.5, 0, 0.5, 1)], [.inUse, .next])
        var editor = ShapeEditor(shape: desk)
        editor.selected = 1
        var state = ShapesScreen(screen: PreviewStates.builtIn, shapes: [desk, writing, review], editor: editor)
        state.windows = [
            ManagedWindow(
                id: WindowID(raw: 1), bundleID: "com.anthropic.claudefordesktop", appName: "Claude",
                title: "Window layout ideas", frame: .zero),
            ManagedWindow(
                id: WindowID(raw: 2), bundleID: "com.google.Chrome", appName: "Chrome", title: "Pull requests",
                frame: .zero),
        ]
        state.filled = Filling.fill(
            desk, windows: state.windows, preference: { _ in .either }, kind: { _ in nil })
        state.minimums = ["com.google.Chrome": CGSize(width: 900, height: 300)]
        state.startsFirst = [3]
        state.apps = [
            SeatApp(bundleID: "com.google.Chrome", name: "Chrome"),
            SeatApp(bundleID: "com.apple.finder", name: "Finder"),
        ]
        return state
    }
}

/// A window with its buttons drawn in.
struct PreviewShell<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Graphite.shell)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Graphite.rim))
            .overlay(alignment: .topLeading) { TrafficLights() }
    }
}

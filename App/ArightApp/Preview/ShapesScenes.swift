import ArightCore
import SwiftUI

/// The stage 2 screens, drawn with fixed shapes for approval.
extension PreviewCatalog {
    static var shapes: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let editing = ShapesSamples.editing()
        let now = NowPage(
            state: PreviewStates.make(seats: 3, waiting: 3), icons: icons, ui: DeskUI(mode: .arranged))
        let window = { (id: String, page: Page, open: UUID?, content: AnyView) in
            PreviewScene(id, width: MainWindowShell.size.width, height: MainWindowShell.size.height) {
                ShellWindow {
                    HStack(spacing: 0) {
                        PageSidebar(selection: page, shapes: editing.shapes, open: open)
                        content
                    }
                }
            }
        }
        let shapesPage = { (id: String, state: ShapesScreen, ui: EditorUI) in
            window(
                id, .shapes, state.editor?.shape.id, AnyView(ShapesPage(state: state, icons: icons, ui: ui)))
        }
        var drawingUI = EditorUI()
        drawingUI.stroke = EditorUI.Stroke(from: CGPoint(x: 0.04, y: 0.64), to: CGPoint(x: 0.52, y: 0.68))
        var refused = editing
        refused.refusal = .notARectangle([0, 1])
        var failed = ShapesScreen(screen: PreviewStates.builtIn, shapes: editing.shapes)
        failed.message = .cannotCapture(.notStraightCuts)
        var asking = editing
        asking.asksToDiscard = true
        var grid = EditorUI(tool: .grid)
        grid.gridSeat = 0
        var rules = editing
        rules.editor?.selected = 2
        let overlay = { (id: String, step: DrawStep) in
            PreviewScene(id, width: 1200, height: 776) {
                DrawOverlayView(state: editing, step: step, icons: icons)
            }
        }
        return [
            window("shell-now", .now, nil, AnyView(now)),
            shapesPage("shapes-editing", editing, drawingUI),
            shapesPage("shapes-kind", rules, EditorUI()),
            shapesPage("shapes-grid", editing, grid),
            shapesPage("shapes-empty", ShapesScreen(screen: PreviewStates.builtIn), EditorUI()),
            shapesPage("shapes-refused", refused, EditorUI(tool: .join)),
            shapesPage("shapes-capture-failed", failed, EditorUI()),
            shapesPage("shapes-asking", asking, EditorUI()),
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
        state.apps = [
            SeatApp(bundleID: "com.google.Chrome", name: "Chrome"),
            SeatApp(bundleID: "com.apple.finder", name: "Finder"),
        ]
        state.unsaved = true
        return state
    }
}

/// A window with its buttons drawn in.
private struct ShellWindow<Content: View>: View {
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

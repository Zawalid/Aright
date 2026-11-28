import ArightCore
import SwiftUI

/// The stage 2 screens, drawn with fixed shapes for approval.
extension PreviewCatalog {
    static var shapes: [PreviewScene] {
        let names = [
            "com.google.Chrome": "Chrome", "com.apple.finder": "Finder",
            "com.anthropic.claudefordesktop": "Claude",
        ]
        let appName = { (id: String) in names[id] ?? id }
        let icons = PreviewIcons.chosen()
        let page = { (state: ShapesScreen) in ShapesPage(state: state, icons: icons, appName: appName) }
        let listed = { (state: ShapesScreen) in
            ShapesPage(state: state, icons: icons, appName: appName, showsStrip: false)
        }
        let editing = ShapesSamples.editing()
        let now = NowPage(
            state: PreviewStates.make(seats: 3, waiting: 3), icons: icons, ui: DeskUI(mode: .arranged))
        let side = { (id: String, selection: Page, open: UUID?, content: AnyView) in
            PreviewScene(id, width: 1200, height: MainWindowShell.size.height) {
                ShellWindow {
                    HStack(spacing: 0) {
                        PageSidebar(selection: selection, shapes: editing.shapes, open: open)
                        content
                    }
                }
            }
        }
        let top = { (id: String, content: AnyView) in
            PreviewScene(id, width: MainWindowShell.size.width, height: MainWindowShell.size.height) {
                ShellWindow {
                    content.overlay(alignment: .topLeading) {
                        Segments(options: Page.allCases.map { ($0, $0.title) }, selection: Page.shapes) { _ in }
                            .padding(.leading, 88)
                            .padding(.top, 14)
                    }
                }
            }
        }
        var refused = editing
        refused.tool = .join
        refused.refusal = .notARectangle([0, 1])
        var failed = ShapesScreen(screen: PreviewStates.builtIn, shapes: editing.shapes)
        failed.message = Branding.Copy.captureFailed
        var drawing = editing
        drawing.editor?.selected = nil
        return [
            side("shell-sidebar-now", .now, nil, AnyView(now)),
            side("shell-sidebar-shapes", .shapes, editing.editor?.shape.id, AnyView(listed(editing))),
            top("shell-switcher-shapes", AnyView(page(editing))),
            side("shapes-empty", .shapes, nil, AnyView(listed(ShapesScreen(screen: PreviewStates.builtIn)))),
            side("shapes-refused", .shapes, editing.editor?.shape.id, AnyView(listed(refused))),
            side("shapes-capture-failed", .shapes, nil, AnyView(listed(failed))),
            PreviewScene("draw-overlay", width: 1200, height: 776) {
                DrawOverlayView(state: drawing, icons: icons, appName: appName)
            },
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
        state.stroke = (CGPoint(x: 0.04, y: 0.64), CGPoint(x: 0.52, y: 0.68))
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

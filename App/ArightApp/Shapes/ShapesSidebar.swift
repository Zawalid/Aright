import ArightCore
import SwiftUI

/// The person's shapes, under Shapes in the sidebar.
struct ShapesSidebar: View {
    let state: ShapesScreen
    let actions: ShapesActions

    var body: some View {
        ForEach(Array(state.shapes.enumerated()), id: \.element.id) { place, shape in
            ShapeRow(
                shape: shape, on: shape.id == state.editor?.shape.id && !state.isChoosing, first: place == 0,
                last: place == state.shapes.count - 1, actions: actions)
        }
        Button(action: actions.new) { SidebarNew(title: Branding.Copy.newShape) }
            .buttonStyle(.plain)
    }
}

/// One shape in the list. Dragging it onto another moves it there.
private struct ShapeRow: View {
    let shape: UserShape
    let on: Bool
    let first: Bool
    let last: Bool
    let actions: ShapesActions

    private var other: Orientation { shape.orientation == .landscape ? .portrait : .landscape }

    var body: some View {
        SidebarItem(title: shape.name, on: on) {
            actions.open(shape.id)
        } lead: {
            ShapeThumb(
                seats: shape.partition.seats, on: on, hovered: false,
                size: shape.orientation == .portrait
                    ? CGSize(width: 13, height: 19) : CGSize(width: 24, height: 16)
            )
            .frame(width: 28, height: 20)
        }
        .modifier(Reorder(id: shape.id, drop: actions.moveShape))
        .contextMenu {
            Button(Branding.Copy.duplicate) { actions.duplicateShape(shape.id) }
            Button(Branding.Copy.turnedCopy(to: other)) { actions.turnShape(shape.id) }
            SwiftUI.Divider()
            Button(Branding.Copy.moveUp) { actions.shiftShape(shape.id, -1) }.disabled(first)
            Button(Branding.Copy.moveDown) { actions.shiftShape(shape.id, 1) }.disabled(last)
            SwiftUI.Divider()
            Button(Branding.Copy.exportShape) { actions.exportShape(shape.id) }
            Button(Branding.Copy.importShapes, action: actions.importShapes)
            SwiftUI.Divider()
            Button(Branding.Copy.delete) { actions.deleteShape(shape.id) }
        }
    }
}

/// Dragging a row and dropping another on it. Left out of pictures, which cannot draw it.
private struct Reorder: ViewModifier {
    let id: UUID
    let drop: (UUID, UUID) -> Void

    @State private var targeted = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if Graphite.offscreen {
            content
        } else {
            content
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(targeted ? Graphite.markLine : .clear)
                )
                .draggable(id.uuidString)
                .dropDestination(for: String.self) { dropped, _ in
                    guard let moved = dropped.first.flatMap(UUID.init(uuidString:)) else { return false }
                    drop(moved, id)
                    return true
                } isTargeted: {
                    targeted = $0
                }
        }
    }
}

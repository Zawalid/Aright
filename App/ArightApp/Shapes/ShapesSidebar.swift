import ArightCore
import SwiftUI

/// The person's shapes, under Shapes in the sidebar.
struct ShapesSidebar: View {
    let state: ShapesScreen
    let actions: ShapesActions

    var body: some View {
        ForEach(state.shapes) { shape in
            let on = shape.id == state.editor?.shape.id && !state.isChoosing
            SidebarItem(title: shape.name, on: on) {
                actions.open(shape.id)
            } lead: {
                ShapeThumb(seats: shape.partition.seats, on: on, hovered: false, size: CGSize(width: 24, height: 16))
                    .frame(width: 28, height: 20)
            }
        }
        Button(action: actions.new) { SidebarNew(title: Branding.Copy.newShape) }
            .buttonStyle(.plain)
    }
}

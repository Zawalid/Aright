import ArightCore
import SwiftUI

/// The person's layouts, under Layouts in the sidebar.
struct LayoutsSidebar: View {
    let state: LayoutsScreen
    let edit: (UUID) -> Void
    let save: () -> Void
    var actions = LayoutsActions()
    /// The person's shapes, to start a layout from.
    var shapes: [UserShape] = []

    var body: some View {
        ForEach(Array(state.layouts.enumerated()), id: \.element.id) { place, layout in
            let on = layout.id == state.editing?.id
            SidebarItem(title: layout.name, on: on) {
                edit(layout.id)
            } lead: {
                ShapeThumb(seats: layout.partition.seats, on: on, hovered: false, size: CGSize(width: 24, height: 16))
                    .frame(width: 28, height: 20)
            }
            .modifier(Reorder(id: layout.id, drop: actions.move))
            .contextMenu {
                Button(Branding.Copy.duplicate) { actions.duplicate(layout.id) }
                Button(Branding.Copy.keepAsShape) { actions.keepAsShape(layout.id) }
                SwiftUI.Divider()
                Button(Branding.Copy.moveUp) { actions.shift(layout.id, -1) }.disabled(place == 0)
                Button(Branding.Copy.moveDown) { actions.shift(layout.id, 1) }
                    .disabled(place == state.layouts.count - 1)
                SwiftUI.Divider()
                Button(Branding.Copy.exportShape) { actions.exportOne(layout.id) }
                Button(Branding.Copy.importLayoutsMenu, action: actions.importFile)
                SwiftUI.Divider()
                Button(Branding.Copy.delete) { actions.deleteLayout(layout.id) }
            }
        }
        Button(action: save) { SidebarNew(title: Branding.Copy.saveScreen) }
            .buttonStyle(.plain)
            .disabled(state.current == nil)
            .opacity(state.current == nil ? 0.45 : 1)
            .help(state.current == nil ? Branding.Copy.layoutsNoScreen : "")
        NewFromShape(shapes: shapes, choose: actions.newFrom) {
            SidebarNew(title: Branding.Copy.newFromShape)
        }
    }
}

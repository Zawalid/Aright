import ArightCore
import SwiftUI

/// The person's layouts, under Layouts in the sidebar.
struct LayoutsSidebar: View {
    let state: LayoutsScreen
    let edit: (UUID) -> Void
    let save: () -> Void

    var body: some View {
        ForEach(state.layouts) { layout in
            let on = layout.id == state.editing?.id
            SidebarItem(title: layout.name, on: on) {
                edit(layout.id)
            } lead: {
                ShapeThumb(seats: layout.partition.seats, on: on, hovered: false, size: CGSize(width: 24, height: 16))
                    .frame(width: 28, height: 20)
            }
        }
        Button(action: save) { SidebarNew(title: Branding.Copy.saveScreen) }
            .buttonStyle(.plain)
            .disabled(state.current == nil)
            .opacity(state.current == nil ? 0.45 : 1)
            .help(state.current == nil ? Branding.Copy.layoutsNoScreen : "")
    }
}

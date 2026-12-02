import AppKit
import ArightCore
import SwiftUI

/// The Apps page, following its model.
struct AppsHost: View {
    let model: AppsModel
    let icons: any IconProviding
    let show: (AppUse) -> Void

    @State private var inUse = false
    @State private var pictured: UUID?

    var body: some View {
        AppsPage(
            row: model.editing, icons: icons, actions: actions, inUse: inUse, aspect: aspect, several: model.several,
            screens: model.screens, shapes: model.shapesMade, pictured: pictured
        )
        .task { await model.refresh() }
        // Each app is first seen as it sits beside the one in use, which is what is chosen here.
        .onChange(of: model.editing?.bundleID) { inUse = false }
    }

    private var aspect: CGFloat {
        guard let size = (NSApp.keyWindow?.screen ?? NSScreen.main)?.frame.size, size.height > 0 else { return 1.55 }
        return size.width / size.height
    }

    private var actions: AppsActions {
        var actions = AppsActions.following(model)
        actions.show = show
        actions.lookInUse = { inUse = $0 }
        actions.picture = { pictured = $0 }
        return actions
    }
}

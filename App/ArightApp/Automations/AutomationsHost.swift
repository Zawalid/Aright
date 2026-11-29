import AppKit
import ArightCore
import SwiftUI

/// The Automations page, following its model.
struct AutomationsHost: View {
    let model: AutomationsModel
    let icons: any IconProviding
    /// Tries one, with the window out of the way.
    let tryIt: (Automation.ID) -> Void

    @State private var ui = AutomationsUI()

    var body: some View {
        AutomationsPage(state: model.screen, icons: icons, actions: actions, ui: ui, aspect: aspect)
            .task { await model.appear() }
            .onDisappear { model.dismiss() }
    }

    private var aspect: CGFloat {
        guard let size = (NSApp.keyWindow?.screen ?? NSScreen.main)?.frame.size, size.height > 0 else { return 1.55 }
        return size.width / size.height
    }

    private var actions: AutomationsActions {
        var actions = AutomationsActions()
        actions.create = { model.create($0, name: Branding.Copy.automationName) }
        actions.change = model.change
        actions.select = { id in
            ui = AutomationsUI()
            model.select(id)
        }
        actions.add = { model.add($0, to: $1) }
        actions.delete = model.delete
        actions.undoDelete = model.undoDelete
        actions.dismiss = model.dismiss
        actions.chooseApp = { chosen in
            if case .app(let bundleID) = FileChooser.item(.app) { chosen(bundleID) }
        }
        actions.tryIt = tryIt
        actions.openSteps = { id in
            ui.adding = id
            ui.typing = nil
        }
        actions.type = { ui.typing = $0 }
        actions.chooseToOpen = { id, kind in
            if let item = FileChooser.item(kind) { model.add(.open(item), to: id) }
        }
        return actions
    }
}

import AppKit
import ArightCore
import SwiftUI
import UniformTypeIdentifiers

/// The Layouts page, following its model, choosing files and recording the open layout's shortcut.
struct LayoutsHost: View {
    let model: LayoutsModel
    let settings: SettingsModel
    let icons: any IconProviding
    /// Applies a layout, with the window out of the way.
    let open: (UUID) -> Void
    let openPermission: () -> Void
    let allowed: () -> Bool

    @State private var recorder = ShortcutRecorder()

    var body: some View {
        LayoutsPage(state: screen, icons: icons, actions: actions, aspect: aspect, shortcut: entry)
            .onChange(of: settings.listening) { _, listening in
                if listening == nil {
                    recorder.stop()
                } else {
                    recorder.start(capture: { settings.capture($0) }, cancel: { settings.cancelRecording() })
                }
            }
            .onChange(of: model.screen.open) { settings.cancelRecording() }
            .onAppear { settings.refresh() }
            .onDisappear {
                settings.cancelRecording()
                recorder.stop()
                model.dismiss()
            }
            // The window keeps what saving now would keep up to date while it is open.
            .task { await model.appear() }
    }

    private var screen: LayoutsScreen {
        var screen = model.screen
        for layout in screen.layouts {
            screen.shortcuts[layout.id] = settings.shortcut(for: .layout(layout.id))
        }
        return screen
    }

    /// The shape of the screen the saved pictures stand for.
    private var aspect: CGFloat {
        guard let size = (NSApp.keyWindow?.screen ?? NSScreen.main)?.frame.size, size.height > 0 else { return 1.55 }
        return size.width / size.height
    }

    private var entry: ShortcutEntry {
        guard let id = model.screen.open else { return ShortcutEntry() }
        if settings.listening == .layout(id) {
            let note = settings.refusal.map { refusal in
                Branding.Copy.shortcutRefusal(refusal) { action in
                    settings.rows.first { $0.action == action }?.name ?? Branding.Copy.actionName(action)
                }
            }
            return ShortcutEntry(listening: true, note: note)
        }
        let taken = settings.rows.contains { $0.action == .layout(id) && $0.isTaken }
        return ShortcutEntry(note: taken ? Branding.Copy.takenNote : nil)
    }

    private var actions: LayoutsActions {
        var actions = LayoutsActions()
        actions.saveScreen = {
            guard allowed() else { return openPermission() }
            Task { await model.saveScreen(name: Branding.Copy.layoutName) }
        }
        actions.importFile = {
            if let file = FileChooser.choose(directories: false, files: true, types: [.json]) { model.read(file) }
        }
        actions.exportFile = {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = Branding.Copy.exportName
            panel.allowedContentTypes = [.json]
            if panel.runModal() == .OK, let file = panel.url { model.export(to: file) }
        }
        actions.edit = model.edit
        actions.open = open
        actions.rename = model.rename
        actions.delete = model.delete
        actions.undoDelete = model.undoDelete
        actions.dismiss = model.dismiss
        actions.setApp = model.setApp
        actions.chooseApp = { seat in
            if case .app(let bundleID) = FileChooser.item(.app) { model.setApp(bundleID, seat: seat) }
        }
        actions.add = add
        actions.addTyped = model.add
        actions.remove = model.remove
        actions.allow = model.allow
        actions.setHidesOthers = model.setHidesOthers
        actions.keep = { model.keep(app: $0, visible: $1) }
        actions.record = {
            if let id = model.screen.open { settings.record(.layout(id)) }
        }
        actions.clearShortcut = {
            if let id = model.screen.open { settings.clear(.layout(id)) }
        }
        actions.cancelImport = model.cancelImport
        actions.acceptImport = { model.accept(allowing: $0) }
        return actions
    }

    private func add(_ kind: OpenItemKind) {
        if let item = FileChooser.item(kind) { model.add(item) }
    }
}

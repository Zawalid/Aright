import AppKit
import ArightCore
import SwiftUI
import UniformTypeIdentifiers

/// What can be done to an automation from its row.
struct AutomationListActions {
    var duplicate: (Automation.ID) -> Void = { _ in }
    /// Puts one where another is.
    var move: (Automation.ID, Automation.ID) -> Void = { _, _ in }
    /// Moves one up (-1) or down (1).
    var shift: (Automation.ID, Int) -> Void = { _, _ in }
    var delete: (Automation.ID) -> Void = { _ in }
    var export: (Automation.ID) -> Void = { _ in }
    var chooseFile: () -> Void = {}
}

/// The Automations page, following its model.
struct AutomationsHost: View {
    let model: AutomationsModel
    let settings: SettingsModel
    let icons: any IconProviding
    /// Tries one, with the window out of the way.
    let tryIt: (Automation.ID) -> Void

    @State private var ui = AutomationsUI()
    @State private var recorder = ShortcutRecorder()

    var body: some View {
        AutomationsPage(state: screen, icons: icons, actions: actions, ui: ui, aspect: aspect, shortcut: entry)
            .onChange(of: settings.listening) { _, listening in
                if listening == nil {
                    recorder.stop()
                } else {
                    recorder.start(capture: { settings.capture($0) }, cancel: { settings.cancelRecording() })
                }
            }
            // Keys waited for belong to the one that was on show, started the way it then was.
            .onChange(of: model.screen.editing?.id) { settings.cancelRecording() }
            .onChange(of: model.screen.editing?.trigger) { settings.cancelRecording() }
            .onAppear { settings.refresh() }
            .task { await model.appear() }
            .onDisappear {
                model.cancelIncoming()
                settings.cancelRecording()
                recorder.stop()
                model.dismiss()
            }
    }

    private var screen: AutomationsScreen {
        var screen = model.screen
        for automation in screen.automations {
            screen.shortcuts[automation.id] = settings.shortcut(for: .automation(automation.id))
        }
        return screen
    }

    private var entry: ShortcutEntry {
        guard let id = model.screen.editing?.id else { return ShortcutEntry() }
        if settings.listening == .automation(id) {
            let note = settings.refusal.map { refusal in
                Branding.Copy.shortcutRefusal(refusal) { action in
                    settings.rows.first { $0.action == action }?.name ?? Branding.Copy.actionName(action)
                }
            }
            return ShortcutEntry(listening: true, note: note)
        }
        let taken = settings.rows.contains { $0.action == .automation(id) && $0.isTaken }
        return ShortcutEntry(note: taken ? Branding.Copy.takenNote : nil)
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
        actions.copy = { text in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
        actions.export = model.chooseExport
        actions.chooseFile = model.chooseFile
        actions.addIncoming = { model.addIncoming(allowing: $0) }
        actions.cancelIncoming = model.cancelIncoming
        actions.putBackTry = { id in Task { await model.putBackTry(id) } }
        actions.recordKeys = { settings.record(.automation($0)) }
        actions.clearKeys = { settings.clear(.automation($0)) }
        actions.openSteps = { id in
            ui.adding = id
            ui.typing = nil
        }
        actions.type = { ui.typing = $0 }
        actions.chooseToOpen = { id, kind in
            if let item = FileChooser.item(kind) { model.add(.open(item), to: id) }
        }
        actions.duplicate = { id in
            guard let name = model.screen.automations.first(where: { $0.id == id })?.name else { return }
            ui = AutomationsUI()
            model.duplicate(id, name: name)
        }
        actions.editStep = edit
        actions.replaceStep = { model.replaceStep(at: $0, with: $1, of: $2) }
        // What is being typed again is found by its place, which these change.
        actions.moveStep = { from, to, id in
            ui.typing = nil
            model.moveStep(from: from, to: to, of: id)
        }
        actions.removeStep = { index, id in
            guard var automation = model.screen.automations.first(where: { $0.id == id }),
                automation.steps.indices.contains(index)
            else { return }
            ui.typing = nil
            automation.steps.remove(at: index)
            model.change(automation)
        }
        actions.drop = { urls, id in
            for item in urls.compactMap(OpenItem.dropped) { model.add(.open(item), to: id) }
        }
        return actions
    }

    private func choose(_ kind: OpenItemKind, for index: Int, of id: Automation.ID) {
        if let chosen = FileChooser.item(kind) { model.replaceStep(at: index, with: .open(chosen), of: id) }
    }

    /// Picks again what a step opens, or puts it back in its field.
    private func edit(_ index: Int, of id: Automation.ID) {
        guard let steps = model.screen.automations.first(where: { $0.id == id })?.steps,
            steps.indices.contains(index)
        else { return }
        let typed: (AutomationsUI.Entry, String)
        switch steps[index] {
        case .open(.web(let address)): typed = (.page, address.absoluteString)
        case .open(.command(let line)): typed = (.command, line)
        case .link(let address): typed = (.link, address.absoluteString)
        case .open(.app): return choose(.app, for: index, of: id)
        case .open(.folder): return choose(.folder, for: index, of: id)
        case .open(.file): return choose(.file, for: index, of: id)
        case .layout, .shape, .hideOthers, .sound, .wait: return
        }
        ui.adding = nil
        ui.typing = AutomationsUI.Typing(automation: id, entry: typed.0, index: index, text: typed.1)
    }
}

extension AutomationsModel {
    /// Asks where to save one, and saves it there.
    func chooseExport(_ id: UUID) {
        guard let name = screen.automations.first(where: { $0.id == id })?.name,
            let place = FileChooser.place(named: Branding.Copy.automationFileName(name), type: .json)
        else { return }
        export(id, to: place)
    }

    /// Asks for a file and shows what it holds.
    func chooseFile() {
        if let place = FileChooser.choose(directories: false, files: true, types: [.json]) { read(place) }
    }
}

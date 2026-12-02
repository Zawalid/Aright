import ArightCore
import SwiftUI

/// The Shapes page, recording the open shape's shortcut.
struct ShapesHost: View {
    let model: ShapesModel
    let settings: SettingsModel
    let icons: any IconProviding
    let actions: ShapesActions

    @State private var recorder = ShortcutRecorder()

    var body: some View {
        ShapesPage(
            state: ShapesScreen(model: model), icons: icons, actions: recording, shortcut: entry, keys: keys
        )
        .task { await model.appear() }
        .onChange(of: settings.listening) { _, listening in
            if listening == nil {
                recorder.stop()
            } else {
                recorder.start(capture: { settings.capture($0) }, cancel: { settings.cancelRecording() })
            }
        }
        .onChange(of: model.editor?.shape.id) { settings.cancelRecording() }
        .onAppear { settings.refresh() }
        .onDisappear {
            settings.cancelRecording()
            recorder.stop()
        }
    }

    private var action: ShortcutAction? { model.editor.map { .shape($0.shape.id) } }

    private var keys: [String]? { action.flatMap { settings.shortcut(for: $0) }?.display }

    private var entry: ShortcutEntry {
        guard let action else { return ShortcutEntry() }
        if settings.listening == action {
            let note = settings.refusal.map { refusal in
                Branding.Copy.shortcutRefusal(refusal) { other in
                    settings.rows.first { $0.action == other }?.name ?? Branding.Copy.actionName(other)
                }
            }
            return ShortcutEntry(listening: true, note: note)
        }
        let taken = settings.rows.contains { $0.action == action && $0.isTaken }
        return ShortcutEntry(note: taken ? Branding.Copy.takenNote : nil)
    }

    private var recording: ShapesActions {
        var actions = self.actions
        actions.record = {
            if let action { settings.record(action) }
        }
        actions.clearShortcut = {
            if let action { settings.clear(action) }
        }
        return actions
    }
}

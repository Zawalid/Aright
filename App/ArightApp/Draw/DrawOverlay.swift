import AppKit
import ArightCore
import Observation
import SwiftUI

/// Dims the screen under the pointer and draws a shape on it. Nothing moves unless the person asks afterwards.
@MainActor
final class DrawOverlay {
    @MainActor
    @Observable
    final class Progress {
        var step = DrawStep.drawing
    }

    private let model: ShapesModel
    private let system: any WindowSystem
    private let arrange: (ScreenID, UUID) -> Void
    private let icons = SystemIcons()
    private let progress = Progress()
    private var panel: FloatingPanel?
    /// True between the shortcut and the panel appearing, so a second press cannot make a second panel.
    private var starting = false
    private let saved: () -> Void

    init(
        model: ShapesModel, system: any WindowSystem, saved: @escaping () -> Void,
        arrange: @escaping (ScreenID, UUID) -> Void
    ) {
        self.saved = saved
        self.model = model
        self.system = system
        self.arrange = arrange
    }

    var isShown: Bool { starting || panel?.isVisible == true }

    func show() {
        guard panel?.isVisible != true else {
            panel?.makeKeyAndOrderFront(nil)
            return
        }
        guard !starting else { return }
        starting = true
        Task {
            defer { starting = false }
            let snapshot = await system.snapshot()
            await model.drawNew(screen: snapshot.pointerScreen)
            present()
        }
    }

    private func present() {
        guard let screen = model.screen else { return }
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let match = NSScreen.screens.first {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == screen.id.raw
        }
        guard let area = (match ?? NSScreen.main)?.visibleFrame else { return }
        progress.step = .drawing
        let panel = FloatingPanel()
        panel.level = .floating
        panel.takesKeys = true
        panel.onCancel = { [weak self] in self?.cancel() }
        let host = NSHostingView(
            rootView: DrawRoot(
                model: model, progress: progress, icons: icons, actions: ShapesActions.following(model),
                draw: drawActions()))
        host.sizingOptions = []
        panel.contentView = host
        panel.setFrame(area, display: true)
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel
    }

    private func close() {
        panel?.orderOut(nil)
        panel = nil
    }

    private func cancel() {
        switch progress.step {
        case .drawing:
            if model.hasDrawn { progress.step = .givingUp } else { close() }
        case .naming, .givingUp: progress.step = .drawing
        case .saved: close()
        }
    }

    private func drawActions() -> DrawActions {
        var actions = DrawActions()
        actions.name = { [weak self] in self?.progress.step = .naming }
        actions.save = { [weak self] in
            Task { [weak self] in
                guard let self else { return }
                if await model.save() {
                    saved()
                    progress.step = .saved
                } else {
                    progress.step = .drawing
                }
            }
        }
        actions.cancel = { [weak self] in self?.cancel() }
        actions.keep = { [weak self] in self?.progress.step = .drawing }
        actions.close = { [weak self] in self?.close() }
        actions.arrange = { [weak self] in
            guard let self, let id = model.editor?.shape.id, let screen = model.screen?.id else { return }
            close()
            arrange(screen, id)
        }
        return actions
    }
}

private struct DrawRoot: View {
    let model: ShapesModel
    let progress: DrawOverlay.Progress
    let icons: any IconProviding
    let actions: ShapesActions
    let draw: DrawActions

    var body: some View {
        DrawOverlayView(
            state: ShapesScreen(model: model), step: progress.step, icons: icons, actions: actions, draw: draw)
    }
}

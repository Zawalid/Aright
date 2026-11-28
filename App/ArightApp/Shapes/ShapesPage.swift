import ArightCore
import SwiftUI

/// Where shapes are made and changed.
struct ShapesPage: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let actions: ShapesActions

    @State private var ui: EditorUI
    /// Digits typed into the name are not seat numbers.
    @FocusState private var typing: Bool

    init(
        state: ShapesScreen, icons: any IconProviding, actions: ShapesActions = ShapesActions(),
        ui: EditorUI = EditorUI()
    ) {
        self.state = state
        self.icons = icons
        self.actions = actions
        _ui = State(initialValue: ui)
    }

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: Graphite.headerHeight)
            HStack(alignment: .top, spacing: 16) {
                // The tools stay against the picture, and the two sit in the middle of the room.
                VStack(spacing: 12) {
                    EditorCanvas(
                        state: state, icons: icons, appName: appName, actions: actions, ui: $ui
                    )
                    .aspectRatio(aspect, contentMode: .fit)
                    .overlay { if state.editor == nil { welcome } }
                    .overlay(alignment: .bottom) { note }
                    .overlay { question }
                    if state.editor != nil {
                        tools
                        Text(Branding.Copy.editorHint).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                    }
                }
                .frame(maxHeight: .infinity)
                if let editor = state.editor {
                    SeatInspector(editor: editor, apps: state.apps, appName: appName, actions: actions) {
                        ui.asksToDelete = true
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .onChange(of: state.editor?.shape.id) { ui = EditorUI(tool: ui.tool) }
        .onChange(of: state.editor?.shape.partition) {
            ui.gridSeat = nil
            ui.joinFrom = nil
            ui.preview = nil
            ui.grab = nil
            ui.grabbedAt = nil
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(characters: CharacterSet(charactersIn: "123456")) { press in
            guard !typing, let number = Int(press.characters), let editor = state.editor,
                editor.shape.rules.indices.contains(number - 1)
            else { return .ignored }
            actions.select(number - 1)
            return .handled
        }
        .onExitCommand {
            ui.gridSeat = nil
            ui.joinFrom = nil
            actions.select(nil)
        }
    }

    private var aspect: CGFloat {
        state.screen.map { $0.frame.width / max($0.frame.height, 1) } ?? 1.55
    }

    private func appName(_ bundleID: String) -> String {
        state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }

    private var header: some View {
        ZStack {
            if let editor = state.editor {
                name(editor.shape.name)
                HStack(spacing: 8) {
                    Spacer()
                    Button(Branding.Copy.useMyWindows, action: actions.capture).buttonStyle(QuietButtonStyle())
                    Button(Branding.Copy.saveShape, action: actions.save)
                        .buttonStyle(AccentButtonStyle(height: 28))
                        .keyboardShortcut("s", modifiers: .command)
                        .disabled(!state.unsaved)
                        .opacity(state.unsaved ? 1 : 0.4)
                }
                .padding(.trailing, 12)
            } else {
                Text(Branding.Copy.pageShapes).font(.system(size: 13, weight: .semibold))
            }
        }
    }

    @ViewBuilder
    private func name(_ current: String) -> some View {
        if Theme.offscreen {
            Text(current.isEmpty ? Branding.Copy.unnamedShape : current).font(.system(size: 13, weight: .semibold))
        } else {
            TextField(Branding.Copy.unnamedShape, text: Binding(get: { current }, set: actions.rename))
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 220)
                .focused($typing)
                .onSubmit(actions.save)
                .accessibilityLabel(Branding.Copy.shapeName)
        }
    }

    private var welcome: some View {
        VStack(spacing: 12) {
            Text(Branding.Copy.firstShapeTitle).font(.system(size: 17, weight: .semibold))
            Text(Branding.Copy.firstShapeBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            HStack(spacing: 8) {
                Button(Branding.Copy.newShape, action: actions.new).buttonStyle(AccentButtonStyle())
                Button(Branding.Copy.useMyWindows, action: actions.capture)
                    .buttonStyle(QuietButtonStyle(height: 32))
                Button(Branding.Copy.drawOnScreen, action: actions.drawOnScreen)
                    .buttonStyle(QuietButtonStyle(height: 32))
            }
        }
    }

    @ViewBuilder
    private var note: some View {
        let text = state.message.map(Branding.Copy.message) ?? state.refusal.map(Branding.Copy.refusal)
        if let text {
            Text(text)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .modifier(Raised(radius: 10))
                .padding(14)
                .allowsHitTesting(false)
        }
    }

    /// Asked over the picture before anything is lost.
    @ViewBuilder
    private var question: some View {
        if state.asksToDiscard {
            ask(Branding.Copy.giveUpChanges(state.editor?.shape.name ?? "")) {
                Button(Branding.Copy.keepEditing, action: actions.keepEditing).buttonStyle(QuietButtonStyle())
                Button(Branding.Copy.discard, action: actions.discard).buttonStyle(AccentButtonStyle(height: 28))
            }
        } else if ui.asksToDelete {
            ask(Branding.Copy.deleteShape(state.editor?.shape.name ?? "")) {
                Button(Branding.Copy.cancel) { ui.asksToDelete = false }.buttonStyle(QuietButtonStyle())
                Button(Branding.Copy.delete) {
                    ui.asksToDelete = false
                    actions.delete()
                }
                .buttonStyle(AccentButtonStyle(height: 28))
            }
        }
    }

    private func ask(_ text: String, @ViewBuilder buttons: () -> some View) -> some View {
        VStack(spacing: 12) {
            Text(text).font(.system(size: 14, weight: .semibold))
            HStack(spacing: 8) { buttons() }
        }
        .padding(20)
        .modifier(Raised(radius: 12))
    }

    private var tools: some View {
        HStack(spacing: 4) {
            ForEach(EditorTool.allCases, id: \.self) { tool in
                let on = tool == ui.tool
                let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
                Button {
                    ui.tool = tool
                    ui.joinFrom = nil
                    ui.gridSeat = tool == .grid ? state.editor?.selected : nil
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tool.symbol)
                        Text(tool.title).font(.system(size: 12, weight: on ? .semibold : .regular))
                    }
                    .foregroundStyle(on ? Graphite.text : Graphite.soft)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(shape.fill(on ? Graphite.chosen : .clear))
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Rectangle().fill(Graphite.rim).frame(width: 1, height: 16).padding(.horizontal, 6)
            Button {
                actions.edit { editor in
                    editor.undo()
                    return nil
                }
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(ToolButtonStyle())
            .keyboardShortcut("z", modifiers: .command)
            .disabled(state.editor?.canUndo != true)
            .accessibilityLabel(Branding.Copy.undo)
            Button {
                actions.edit { editor in
                    editor.redo()
                    return nil
                }
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .buttonStyle(ToolButtonStyle())
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(state.editor?.canRedo != true)
            .accessibilityLabel(Branding.Copy.redo)
        }
    }
}

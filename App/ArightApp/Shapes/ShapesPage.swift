import ArightCore
import SwiftUI

/// Where shapes are made and changed. Everything is saved as it is done.
struct ShapesPage: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let actions: ShapesActions

    @State private var ui: EditorUI
    /// Digits typed into the name are not box numbers.
    @FocusState private var typing: Bool
    /// The page itself, which takes the keys once a box or a line is used.
    @FocusState private var editing: Bool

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
            header.frame(height: Graphite.headerHeight).padding(.horizontal, 16)
            if let editor = state.editor, !state.isChoosing {
                canvas(editor)
            } else {
                ShapePicker(state: state, icons: icons, actions: actions)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .overlay(alignment: .bottom) { toast }
        .onChange(of: state.editor?.shape.id) { ui = EditorUI() }
        .onChange(of: state.editor?.shape.partition) {
            ui.preview = nil
            ui.dragged = nil
            ui.split = nil
            ui.stroke = nil
        }
        .focusable()
        .focused($editing)
        .focusEffectDisabled()
        .onKeyPress(characters: CharacterSet(charactersIn: "123456")) { press in
            guard !typing, let number = Int(press.characters), let editor = state.editor,
                editor.shape.rules.indices.contains(number - 1)
            else { return .ignored }
            ui.menu = number - 1
            actions.select(number - 1)
            return .handled
        }
        .onExitCommand(perform: closeMenu)
    }

    private func takeKeys() {
        if !editing { editing = true }
    }

    private func closeMenu() {
        takeKeys()
        ui.menu = nil
        actions.select(nil)
    }

    private func appName(_ bundleID: String) -> String {
        state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }

    @ViewBuilder
    private var header: some View {
        HStack(spacing: 12) {
            if let editor = state.editor, !state.isChoosing {
                name(editor.shape.name)
                if state.message == nil {
                    Label(Branding.Copy.saved, systemImage: "checkmark")
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.soft)
                }
                Spacer(minLength: 8)
                Button {
                    actions.setInCycle(!editor.shape.inCycle)
                } label: {
                    HStack(spacing: 8) {
                        OnOff(on: editor.shape.inCycle)
                        Text(Branding.Copy.useWhenArranging)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(editor.shape.inCycle ? .isSelected : [])
                .padding(.trailing, 4)
                Button(Branding.Copy.delete, action: actions.delete).buttonStyle(QuietButtonStyle(height: 30))
                Button(Branding.Copy.tryIt) { actions.tryIt(editor.shape.id) }
                    .buttonStyle(AccentButtonStyle(height: 30))
            } else {
                Text(Branding.Copy.newShape).font(.system(size: 17, weight: .semibold))
                Spacer()
            }
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private func name(_ current: String) -> some View {
        if Graphite.offscreen {
            Text(current).font(.system(size: 17, weight: .semibold))
        } else {
            TextField(Branding.Copy.shapeName, text: Binding(get: { current }, set: actions.rename))
                .textFieldStyle(.plain)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 220)
                .focused($typing)
                .onSubmit { typing = false }
                .accessibilityLabel(Branding.Copy.shapeName)
        }
    }

    private func canvas(_ editor: ShapeEditor) -> some View {
        VStack(spacing: 14) {
            EditorCanvas(
                state: state, icons: icons, appName: appName, actions: actions, ui: $ui, touched: takeKeys
            )
            .aspectRatio(
                state.screen.map { $0.frame.width / max($0.frame.height, 1) } ?? 1.55, contentMode: .fit)
            HStack(spacing: 4) {
                history("arrow.uturn.backward", Branding.Copy.undo, enabled: editor.canUndo, key: [.command]) {
                    $0.undo()
                }
                history("arrow.uturn.forward", Branding.Copy.redo, enabled: editor.canRedo, key: [.command, .shift]) {
                    $0.redo()
                }
                Text(Branding.Copy.editorHint).foregroundStyle(Graphite.soft).padding(.leading, 8)
                Spacer(minLength: 0)
            }
            .lineLimit(1)
        }
        .frame(maxHeight: .infinity)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .background(Color.clear.contentShape(Rectangle()).onTapGesture(perform: closeMenu))
    }

    private func history(
        _ symbol: String, _ label: String, enabled: Bool, key: EventModifiers,
        change: @escaping (inout ShapeEditor) -> Void
    ) -> some View {
        Button {
            closeMenu()
            actions.edit { editor in
                change(&editor)
                return nil
            }
        } label: {
            Image(systemName: symbol)
        }
        .buttonStyle(ToolButtonStyle())
        // While a name is being typed, Command-Z belongs to the typing.
        .keyboardShortcut(typing ? nil : KeyboardShortcut("z", modifiers: key))
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    /// The one line of news: a problem, why nothing happened, or a delete that can be taken back.
    @ViewBuilder
    private var toast: some View {
        let problem = state.message.map(Branding.Copy.message) ?? state.refusal.map(Branding.Copy.refusal)
        if let gone = state.deleted {
            HStack(spacing: 12) {
                Text(Branding.Copy.deleted(gone.name))
                Button(Branding.Copy.undo, action: actions.undoDelete).buttonStyle(AccentButtonStyle(height: 26))
            }
            .padding(.leading, 14)
            .padding(6)
            .modifier(Raised(radius: 10))
            .padding(.bottom, 56)
        } else if let problem {
            Text(problem)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .modifier(Raised(radius: 10))
                .padding(.bottom, 56)
                .allowsHitTesting(false)
        }
    }
}

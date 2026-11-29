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
        Group {
            if let editor = state.editor, !state.isChoosing {
                StageFrame {
                    list
                } head: {
                    head(editor)
                } stage: {
                    canvas
                } controls: {
                    controls(editor)
                } tray: {
                    ShapeTray(state: state, actions: actions)
                } side: {
                    ShapeSide(
                        editor: editor, apps: state.apps, icons: icons, appName: appName, actions: actions, ui: $ui,
                        touched: takeKeys, closeMenu: closeMenu)
                }
            } else {
                StageFrame(lower: false) {
                    list
                } head: {
                    StageHead(note: Branding.Copy.pickClosest) {
                        Text(Branding.Copy.newShape)
                    } actions: {
                        EmptyView()
                    }
                } stage: {
                    ShapePicker(state: state, icons: icons, actions: actions)
                } controls: {
                    EmptyView()
                } tray: {
                    EmptyView()
                } side: {
                    EmptyView()
                }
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

    private var list: some View {
        ListColumn(title: Branding.Copy.yourShapes) {
            ForEach(state.shapes) { shape in
                let on = shape.id == state.editor?.shape.id && !state.isChoosing
                ListRow(
                    title: shape.name,
                    note: Branding.Copy.shapeSummary(shape.partition.seats.count, inUse: shape.inCycle), on: on
                ) {
                    actions.open(shape.id)
                } lead: {
                    ShapeThumb(
                        seats: shape.partition.seats, on: on, hovered: false, size: CGSize(width: 36, height: 24)
                    )
                    .frame(width: 42, height: 30)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.shell))
                }
            }
            Button(action: actions.new) {
                NewRowLabel(title: Branding.Copy.newShape, note: Branding.Copy.newShapeNote)
            }
            .buttonStyle(.plain)
        }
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

    private func head(_ editor: ShapeEditor) -> some View {
        StageHead(note: Branding.Copy.shapeNote) {
            name(editor.shape.name)
        } actions: {
            Button(Branding.Copy.drawOne, action: actions.drawOnScreen).buttonStyle(QuietButtonStyle(height: 30))
                .help(Branding.Copy.drawOnScreen)
            Button(Branding.Copy.delete, action: actions.delete).buttonStyle(QuietButtonStyle(height: 30))
        }
    }

    @ViewBuilder
    private func name(_ current: String) -> some View {
        if Graphite.offscreen {
            Text(current)
        } else {
            TextField(Branding.Copy.shapeName, text: Binding(get: { current }, set: actions.rename))
                .textFieldStyle(.plain)
                .frame(maxWidth: 260)
                .focused($typing)
                .onSubmit { typing = false }
                .accessibilityLabel(Branding.Copy.shapeName)
        }
    }

    private var canvas: some View {
        EditorCanvas(state: state, icons: icons, appName: appName, actions: actions, ui: $ui, touched: takeKeys)
            .background(Color.clear.contentShape(Rectangle()).onTapGesture(perform: closeMenu))
    }

    private func controls(_ editor: ShapeEditor) -> some View {
        HStack(spacing: 6) {
            history("arrow.uturn.backward", Branding.Copy.undo, enabled: editor.canUndo, key: [.command]) {
                $0.undo()
            }
            history("arrow.uturn.forward", Branding.Copy.redo, enabled: editor.canRedo, key: [.command, .shift]) {
                $0.redo()
            }
            if state.message == nil {
                Label(Branding.Copy.saved, systemImage: "checkmark")
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.soft)
                    .padding(.leading, 8)
            }
            Spacer(minLength: 0)
            Button(Branding.Copy.tryIt) { actions.tryIt(editor.shape.id) }
                .buttonStyle(KeyButtonStyle())
                .padding(.trailing, 0)
        }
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
            .padding(.bottom, TrayMetrics.height + 90)
        } else if let problem {
            Text(problem)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .modifier(Raised(radius: 10))
                .padding(.bottom, TrayMetrics.height + 90)
                .allowsHitTesting(false)
        }
    }
}

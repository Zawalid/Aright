import ArightCore
import SwiftUI

/// Where shapes are made and changed. Everything is saved as it is done.
struct ShapesPage: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let actions: ShapesActions
    /// The open shape's shortcut while it is being typed, or when the system refused it.
    var shortcut = ShortcutEntry()
    var keys: [String]?

    @State private var ui: EditorUI
    /// Digits typed into the name are not box numbers.
    @FocusState private var typing: Bool
    /// The page itself, which takes the keys once a box or a line is used.
    @FocusState private var editing: Bool

    init(
        state: ShapesScreen, icons: any IconProviding, actions: ShapesActions = ShapesActions(),
        ui: EditorUI = EditorUI(), shortcut: ShortcutEntry = ShortcutEntry(), keys: [String]? = nil
    ) {
        self.shortcut = shortcut
        self.keys = keys
        self.state = state
        self.icons = icons
        self.actions = actions
        _ui = State(initialValue: ui)
    }

    var body: some View {
        Group {
            if let editor = state.editor, !state.isChoosing {
                StageFrame {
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
                        touched: takeKeys, closeMenu: closeMenu, shortcut: shortcut, keys: keys,
                        warnings: warnings(editor),
                        starts: state.startsFirst, perScreen: state.windowsPerScreen, screenName: state.screen?.name)
                }
            } else {
                StageFrame(lower: false) {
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
            guard !isTyping, let number = Int(press.characters), let editor = state.editor,
                editor.shape.rules.indices.contains(number - 1)
            else { return .ignored }
            ui.menu = number - 1
            actions.select(number - 1)
            return .handled
        }
        .onKeyPress(.delete) { removeSelected() }
        .onKeyPress(.deleteForward) { removeSelected() }
        .onExitCommand(perform: closeMenu)
    }

    private var isTyping: Bool { typing || ui.typingSize }

    /// Takes the chosen box away, as the button does.
    private func removeSelected() -> KeyPress.Result {
        guard !isTyping, let box = ui.menu, let editor = state.editor, editor.shape.partition.seats.count > 1 else {
            return .ignored
        }
        closeMenu()
        actions.edit { $0.remove(box) }
        return .handled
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
        StageHead(note: note(editor)) {
            name(editor.shape.name)
        } actions: {
            ViewThatFits(in: .horizontal) {
                headButtons(compact: false)
                headButtons(compact: true)
            }
        }
    }

    /// How many boxes, and where it comes up when that is not here.
    private func note(_ editor: ShapeEditor) -> String {
        let boxes = Branding.Copy.shapeSummaryNote(editor.shape.partition.seats.count)
        if !state.suitsKind { return Branding.Copy.forScreen(boxes, editor.shape.orientation) }
        return state.elsewhere.map { Branding.Copy.boxesOnlyOn(boxes, $0) } ?? boxes
    }

    private func warnings(_ editor: ShapeEditor) -> [ShapeWarning] {
        guard state.suitsScreen, let area = state.screen?.usable.size else { return [] }
        return ShapeAdvice.warnings(editor.shape, area: area, minimum: { state.minimums[$0] })
    }

    private func headButtons(compact: Bool) -> some View {
        HStack(spacing: 8) {
            GlassMenu {
                Button(Branding.Copy.flipSideToSide) { actions.edit { $0.flip(sideToSide: true) } }
                Button(Branding.Copy.flipTopToBottom) { actions.edit { $0.flip(sideToSide: false) } }
                SwiftUI.Divider()
                if let shape = state.editor?.shape {
                    Button(Branding.Copy.turnedCopy(to: shape.orientation == .landscape ? .portrait : .landscape)) {
                        actions.turnShape(shape.id)
                    }
                }
            } label: {
                headLabel(Branding.Copy.flip, symbol: "arrow.left.arrow.right", compact: compact)
            }
            Button(action: actions.duplicate) {
                headLabel(Branding.Copy.duplicate, symbol: "plus.square.on.square", compact: compact)
            }
            .buttonStyle(.plain)
            Button(action: actions.drawOnScreen) {
                headLabel(Branding.Copy.drawOne, symbol: "scribble", compact: compact)
            }
            .buttonStyle(.plain)
            .help(Branding.Copy.drawOnScreen)
            Button(action: actions.delete) {
                headLabel(Branding.Copy.delete, symbol: "trash", compact: compact)
            }
            .buttonStyle(.plain)
        }
    }

    /// A quiet button face: the name and a symbol, or the symbol alone when there is little room.
    private func headLabel(_ title: String, symbol: String, compact: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
            if !compact { Text(title) }
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Graphite.text)
        .padding(.horizontal, compact ? 9 : 12)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.chosen))
        .contentShape(Rectangle())
        .help(title)
        .accessibilityLabel(title)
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

    private var hint: String {
        if !state.suitsKind, let shape = state.editor?.shape {
            return Branding.Copy.hintOtherScreen(shape.orientation)
        }
        if let elsewhere = state.elsewhere { return Branding.Copy.hintElsewhere(elsewhere) }
        return ui.showsWindows ? Branding.Copy.hintPreview : Branding.Copy.hintShape
    }

    private var canvas: some View {
        VStack(spacing: 8) {
            EditorCanvas(state: state, icons: icons, appName: appName, actions: actions, ui: $ui, touched: takeKeys)
                .background(Color.clear.contentShape(Rectangle()).onTapGesture(perform: closeMenu))
            HintLine(text: hint).frame(height: 18)
        }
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
            if state.suitsScreen {
                Segments(
                    options: [(false, Branding.Copy.showRules), (true, Branding.Copy.showWindows)],
                    selection: ui.showsWindows
                ) { ui.showsWindows = $0 }
            }
            Spacer(minLength: 0)
            Button(Branding.Copy.tryIt) { actions.tryIt(editor.shape.id) }
                .buttonStyle(KeyButtonStyle())
                .disabled(!state.suitsScreen)
                .help(state.suitsScreen ? "" : hint)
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
        .keyboardShortcut(isTyping ? nil : KeyboardShortcut("z", modifiers: key))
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

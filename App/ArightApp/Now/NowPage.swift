import ArightCore
import SwiftUI

/// What the Now page can ask for. The window connects these to the canvas model.
struct NowActions {
    var makeMain: (WindowID) -> Void = { _ in }
    var swap: (WindowID, WindowID) -> Void = { _, _ in }
    var pick: (MapEntry) -> Void = { _ in }
    var setMainShare: (CGFloat) -> Void = { _ in }
    /// Moves a line between windows; the main line sets the main width.
    var resize: (LayoutNode.Handle, CGFloat) -> Void = { _, _ in }
    var resetSizes: () -> Void = {}
    var resetLine: (LayoutNode.Handle) -> Void = { _ in }
    /// A shape of the person's own, from the strip.
    var editShape: (UUID) -> Void = { _ in }
    var leaveOut: (UUID) -> Void = { _ in }
    var moveShape: (UUID, Int) -> Void = { _, _ in }
    var setGap: (CGFloat) -> Void = { _ in }
    var setPreference: (AppPreference, WindowID) -> Void = { _, _ in }
    var chooseScreen: (ScreenID) -> Void = { _ in }
    var arrange: () -> Void = {}
    var putBack: () -> Void = {}
    var openPermission: () -> Void = {}
    var setWindowsPerScreen: (Int) -> Void = { _ in }
    var duplicate: (MapEntry) -> Void = { _ in }
    /// Keeps the shape on show, or with none the windows as they are, as a layout.
    var keepAsLayout: (MapEntry?, ScreenID) -> Void = { _, _ in }
    /// Keeps the shape on show, or with none the windows as they are, as a shape of the person's own.
    var keepAsShape: (MapEntry?) -> Void = { _ in }
}

/// The person's screen as it is, what a press does to it, and the ways to change that.
struct NowPage: View {
    let state: CanvasState?
    let icons: any IconProviding
    let actions: NowActions
    /// The arrange shortcut's key caps.
    let keys: [String]

    @State private var ui: DeskUI
    /// The short wait between showing the seats and moving the real windows.
    @State private var pending: Task<Void, Never>?
    /// The page takes the keys: arrows change the shape, Return arranges, a number makes that window main.
    @FocusState private var focused: Bool
    @State private var hint = DeskHint.idle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        state: CanvasState?, icons: any IconProviding, actions: NowActions = NowActions(), ui: DeskUI = DeskUI(),
        keys: [String] = Branding.standardKeys
    ) {
        self.keys = keys
        self.state = state
        self.icons = icons
        self.actions = actions
        _ui = State(initialValue: ui)
    }

    var body: some View {
        StageFrame(lower: arrangeable != nil) {
            NowHead(state: state, actions: actions, ui: $ui)
        } stage: {
            VStack(spacing: 8) {
                DeskView(state: state, icons: icons, actions: actions, ui: $ui, hint: $hint)
                if arrangeable != nil { HintLine(text: hintText).frame(height: 18) }
            }
        } controls: {
            if let arrangeable {
                NowControls(state: arrangeable, actions: actions, keys: keys, ui: $ui, arrange: arrange)
            }
        } tray: {
            if let arrangeable { NowTray(state: arrangeable, actions: actions, ui: $ui) }
        } side: {
            NowSide(state: state, icons: icons, actions: actions, ui: $ui)
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .onExitCommand { ui.selected = nil }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear { focused = true }
        .onKeyPress(.leftArrow) { step(-1) }
        .onKeyPress(.rightArrow) { step(1) }
        .onKeyPress(.return) { press() }
        .onKeyPress(characters: CharacterSet(charactersIn: "123456")) { key in
            guard let number = Int(key.characters),
                let seat = arrangeable?.seats.first(where: { $0.index == number - 1 }),
                seat.index != 0
            else { return .ignored }
            actions.makeMain(seat.id)
            return .handled
        }
        .onChange(of: state) { ui.reconcile(with: state) }
        // Going back to the windows as they are takes the press back, and so does leaving the page.
        .onChange(of: ui.mode) {
            if ui.mode == .asItIs { cancelPending() }
        }
        .onDisappear { cancelPending() }
    }

    /// The picture of the desktop, when there is something on it to arrange.
    private var arrangeable: CanvasState? {
        guard let state, state.trusted, !state.seats.isEmpty else { return nil }
        return state
    }

    /// What can be done with what the pointer is on.
    private var hintText: String {
        if let asking = ui.asking, let shape = state?.map?.unavailable.first(where: { $0.id == asking }) {
            return "\(shape.name). \(Branding.Copy.shapeReason(shape.reason))"
        }
        guard ui.mode == .arranged else { return Branding.Copy.hintAsItIs }
        return switch hint {
        case .idle: Branding.Copy.hintChoose
        case .inUse: Branding.Copy.hintInUse
        case .window: Branding.Copy.hintWindow
        case .line: Branding.Copy.hintLine
        }
    }

    /// The next or the earlier shape of the strip.
    private func step(_ by: Int) -> KeyPress.Result {
        guard let state = arrangeable, let map = state.map else { return .ignored }
        let order = Desk.strip(state)
        guard let place = order.firstIndex(of: map.current), !order.isEmpty else { return .ignored }
        let next = order[((place + by) % order.count + order.count) % order.count]
        ui.peek = nil
        ui.selected = nil
        ui.mode = .arranged
        actions.pick(map.entries[next])
        return .handled
    }

    private func press() -> KeyPress.Result {
        guard arrangeable != nil else { return .ignored }
        arrange()
        return .handled
    }

    private func cancelPending() {
        pending?.cancel()
        pending = nil
    }

    /// Shows the windows taking their seats, then moves the real ones.
    private func arrange() {
        guard pending == nil else { return }
        ui.peek = nil
        ui.selected = nil
        guard ui.mode == .asItIs, !reduceMotion else {
            ui.mode = .arranged
            actions.arrange()
            return
        }
        ui.mode = .arranged
        pending = Task {
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            pending = nil
            actions.arrange()
        }
    }
}

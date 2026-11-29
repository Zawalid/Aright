import ArightCore
import SwiftUI

/// What the Now page can ask for. The window connects these to the canvas model.
struct NowActions {
    var makeMain: (WindowID) -> Void = { _ in }
    var swap: (WindowID, WindowID) -> Void = { _, _ in }
    var pick: (MapEntry) -> Void = { _ in }
    var setMainShare: (CGFloat) -> Void = { _ in }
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
        VStack(spacing: 0) {
            NowHeader(state: state, actions: actions, ui: $ui)
                .frame(height: Graphite.headerHeight)
            DeskView(state: state, icons: icons, actions: actions, ui: $ui)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 16)
            if let state, state.trusted, !state.seats.isEmpty, !state.waiting.isEmpty {
                WaitingShelf(
                    waiting: state.waiting, lastSeat: state.seats.last?.id, icons: icons, actions: actions, ui: $ui
                )
                .padding(.horizontal, 16)
                .padding(.top, 10)
            }
            // With nothing to arrange there is nothing to say under the desk, which takes the room.
            if let state, state.trusted, !state.seats.isEmpty {
                NowConsole(state: state, actions: actions, keys: keys, ui: $ui, arrange: arrange)
                    .frame(height: Graphite.consoleHeight)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            } else {
                Color.clear.frame(height: 16)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if ui.showsGap, let state, !state.seats.isEmpty {
                GapCard(state: state, actions: actions)
                    .padding(.trailing, 140)
                    .padding(.bottom, Graphite.consoleHeight + 18)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .onExitCommand {
            ui.selected = nil
            ui.showsGap = false
        }
        .onChange(of: state) { ui.reconcile(with: state) }
        // Going back to the windows as they are takes the press back, and so does leaving the page.
        .onChange(of: ui.mode) {
            if ui.mode == .asItIs { cancelPending() }
        }
        .onDisappear { cancelPending() }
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
        ui.showsGap = false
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

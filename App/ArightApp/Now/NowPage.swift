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
}

/// What the page is showing, apart from the desktop itself.
struct NowUI: Equatable {
    /// Seats drawn as outlines before anything moves.
    enum Peek: Equatable {
        case plan
        case shape(Int)
    }

    /// The main width while its grip is held.
    struct Drag: Equatable {
        var share: CGFloat
        /// True when a window stops the width where it is.
        var held: Bool
    }

    var mode = DeskMode.asItIs
    var peek: Peek?
    var selected: WindowID?
    var drag: Drag?
    var showsGap = false
}

/// The person's screen as it is, what a press does to it, and the ways to change that.
struct NowPage: View {
    let state: CanvasState?
    let icons: any IconProviding
    let actions: NowActions

    @State private var ui: NowUI
    @State private var arranging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: CanvasState?, icons: any IconProviding, actions: NowActions = NowActions(), ui: NowUI = NowUI()) {
        self.state = state
        self.icons = icons
        self.actions = actions
        _ui = State(initialValue: ui)
    }

    var body: some View {
        VStack(spacing: 0) {
            NowHeader(state: state, icons: icons, actions: actions, ui: $ui)
                .frame(height: Graphite.headerHeight)
            DeskView(state: state, icons: icons, actions: actions, ui: $ui)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 16)
            // With nothing to arrange there is nothing to say under the desk, which takes the room.
            if let state, state.trusted, !state.seats.isEmpty {
                NowConsole(state: state, actions: actions, ui: $ui, arrange: arrange)
                    .frame(height: Graphite.consoleHeight)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            } else {
                Color.clear.frame(height: 16)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if ui.showsGap, let state, !state.seats.isEmpty {
                GapCard(gap: state.gap, commit: actions.setGap)
                    .padding(.trailing, 128)
                    .padding(.bottom, Graphite.consoleHeight + 18)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .onExitCommand {
            ui.selected = nil
            ui.showsGap = false
        }
        .onChange(of: state) {
            // The new picture replaces whatever was being previewed.
            ui.drag = nil
            if let selected = ui.selected, state?.seats.contains(where: { $0.id == selected }) != true {
                ui.selected = nil
            }
        }
    }

    /// Shows the windows taking their seats, then moves the real ones.
    private func arrange() {
        guard !arranging else { return }
        ui.peek = nil
        ui.selected = nil
        ui.showsGap = false
        guard ui.mode == .asItIs, !reduceMotion else {
            ui.mode = .arranged
            actions.arrange()
            return
        }
        ui.mode = .arranged
        arranging = true
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            actions.arrange()
            arranging = false
        }
    }
}

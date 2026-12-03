import ArightCore
import SwiftUI

/// SwiftUI has a `Layout` too; in this app the word means a saved setup.
typealias Layout = ArightCore.Layout

struct LayoutsActions {
    var saveScreen: () -> Void = {}
    var importFile: () -> Void = {}
    var exportFile: () -> Void = {}
    var edit: (UUID?) -> Void = { _ in }
    var open: (UUID) -> Void = { _ in }
    var rename: (String) -> Void = { _ in }
    var delete: () -> Void = {}
    var setApp: (String?, Int) -> Void = { _, _ in }
    /// Picks any installed app for a seat.
    var chooseApp: (Int) -> Void = { _ in }
    var add: (OpenItemKind) -> Void = { _ in }
    var addTyped: (OpenItem) -> Void = { _ in }
    var remove: (Int) -> Void = { _ in }
    /// Chooses another app, folder or file where an item is.
    var change: (Int, OpenItemKind) -> Void = { _, _ in }
    var replace: (Int, OpenItem) -> Void = { _, _ in }
    var moveItem: (Int, Int) -> Void = { _, _ in }
    var drop: ([URL]) -> Void = { _ in }
    /// What a box's app is asked to show.
    var setShows: (OpenItem?, Int) -> Void = { _, _ in }
    var chooseShows: (Int, OpenItemKind) -> Void = { _, _ in }
    var setScreen: (String) -> Void = { _ in }
    var undoOpen: () -> Void = {}
    var newFrom: (UserShape) -> Void = { _ in }
    var keepAsShape: (UUID) -> Void = { _ in }
    var allow: (OpenItem) -> Void = { _ in }
    var setHidesOthers: (Bool) -> Void = { _ in }
    var keep: (String, Bool) -> Void = { _, _ in }
    var record: () -> Void = {}
    var cancelImport: () -> Void = {}
    var acceptImport: (_ allowing: Bool) -> Void = { _ in }
    var clearShortcut: () -> Void = {}
    var undoDelete: () -> Void = {}
    var dismiss: () -> Void = {}
    var reshape: ((inout ShapeEditor) -> EditRefusal?) -> Void = { _ in }
    var updateFromScreen: () -> Void = {}
    /// A layout of the list, without opening it first.
    var duplicate: (UUID) -> Void = { _ in }
    var deleteLayout: (UUID) -> Void = { _ in }
    var move: (UUID, UUID) -> Void = { _, _ in }
    var shift: (UUID, Int) -> Void = { _, _ in }
    var exportOne: (UUID) -> Void = { _ in }
}

/// The open layout's shortcut while it is being typed, or when the system refused it.
struct ShortcutEntry: Equatable {
    var listening = false
    var note: String?
}

enum OpenItemKind: CaseIterable {
    case app, folder, file, web, command

    var title: String {
        switch self {
        case .app: Branding.Copy.addApp
        case .folder: Branding.Copy.addFolder
        case .file: Branding.Copy.addFile
        case .web: Branding.Copy.addWeb
        case .command: Branding.Copy.addCommand
        }
    }
}

/// What is open on the page, which the model need not know.
struct LayoutsUI: Equatable {
    /// What is being pointed at, drawn or dragged on the picture.
    var board = EditorUI()
    /// The seat whose choices are open.
    var seat: Int? {
        get { board.menu }
        set { board.menu = newValue }
    }
    /// A web page or command being typed.
    var typing: OpenItemKind?
    /// The item being retyped; nil while a new one is.
    var changing: Int?
    /// The box a web page is being typed for.
    var box: Int?
    var text = ""
}

/// Saved setups: the list, and the screen the open one makes.
struct LayoutsPage: View {
    let state: LayoutsScreen
    let icons: any IconProviding
    var actions: LayoutsActions
    var aspect: CGFloat
    var shortcut: ShortcutEntry
    /// The person's shapes, to start the first layout from.
    var shapes: [UserShape] = []

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var ui: LayoutsUI
    @FocusState private var typing: Bool
    /// Whether the page itself has the keys.
    @FocusState private var editing: Bool

    init(
        state: LayoutsScreen, icons: any IconProviding, actions: LayoutsActions = LayoutsActions(),
        aspect: CGFloat = 1.55, ui: LayoutsUI = LayoutsUI(), shortcut: ShortcutEntry = ShortcutEntry(),
        shapes: [UserShape] = []
    ) {
        self.shapes = shapes
        self.state = state
        self.icons = icons
        self.actions = actions
        self.aspect = aspect
        self.shortcut = shortcut
        _ui = State(initialValue: ui)
    }

    var body: some View {
        Group {
            if let layout = state.editing {
                editor(layout)
            } else {
                empty
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .onChange(of: state.editing?.id) { ui = LayoutsUI() }
        .onChange(of: state.editing?.partition) {
            ui.board.preview = nil
            ui.board.dragged = nil
            ui.board.split = nil
            ui.board.stroke = nil
            if let seat = ui.seat, seat >= (state.editing?.partition.seats.count ?? 0) { ui.seat = nil }
        }
        .focusable()
        .focused($editing)
        .focusEffectDisabled()
        .onKeyPress(characters: CharacterSet(charactersIn: "123456")) { press in
            guard !isTyping, let number = Int(press.characters), let layout = state.editing,
                layout.partition.seats.indices.contains(number - 1)
            else { return .ignored }
            ui.seat = number - 1
            return .handled
        }
        .onKeyPress(.delete) { removeChosen() }
        .onKeyPress(.deleteForward) { removeChosen() }
        .onExitCommand { ui.seat = nil }
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) { toast }
                .animation(Motion.glide(reduced), value: state.deleted?.id)
                .animation(Motion.glide(reduced), value: state.refusal)
                .animation(Motion.glide(reduced), value: state.message)
        }
        .overlay {
            if let plan = state.importing {
                ImportCard(plan: plan, actions: actions, appName: appName)
            }
        }
    }

    private var isTyping: Bool { typing || ui.typing != nil || ui.board.typingSize }

    private func takeKeys() {
        if !editing { editing = true }
    }

    private func removeChosen() -> KeyPress.Result {
        guard !isTyping, let box = ui.seat, (state.editing?.partition.seats.count ?? 0) > 1 else { return .ignored }
        ui.seat = nil
        actions.reshape { $0.remove(box) }
        return .handled
    }

    private func editor(_ layout: Layout) -> some View {
        StageFrame {
            StageHead(note: Branding.Copy.opensOn(layout.screenName, connected: state.screens)) {
                name(layout)
            } actions: {
                ViewThatFits(in: .horizontal) {
                    headButtons(layout, compact: false)
                    headButtons(layout, compact: true)
                }
            }
        } stage: {
            VStack(spacing: 8) {
                ScreenStage(aspect: aspect) { board(layout) }
                    .background(Color.clear.contentShape(Rectangle()).onTapGesture { ui.seat = nil })
                HintLine(text: Branding.Copy.hintLayout).frame(height: 18)
            }
        } controls: {
            HStack(spacing: 6) {
                history("arrow.uturn.backward", Branding.Copy.undo, state.editor?.canUndo ?? false, [.command]) {
                    $0.undo()
                }
                history(
                    "arrow.uturn.forward", Branding.Copy.redo, state.editor?.canRedo ?? false, [.command, .shift]
                ) { $0.redo() }
                if state.message == nil {
                    Label(Branding.Copy.saved, systemImage: "checkmark")
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.soft)
                        .padding(.leading, 8)
                }
                Spacer(minLength: 0)
                Button(Branding.Copy.openLayout) { actions.open(layout.id) }.buttonStyle(KeyButtonStyle())
            }
        } tray: {
            LayoutTray(layout: layout, appName: appName, actions: actions, ui: $ui)
        } side: {
            LayoutSide(
                layout: layout, state: state, icons: icons, appName: appName, actions: actions, shortcut: shortcut,
                ui: $ui, touched: takeKeys)
        }
    }

    private func headButtons(_ layout: Layout, compact: Bool) -> some View {
        HStack(spacing: 8) {
            Button(action: actions.updateFromScreen) {
                HeadLabel(title: Branding.Copy.updateFromScreenShort, symbol: "arrow.clockwise", compact: compact)
            }
            .help(Branding.Copy.updateHelp)
            Button {
                actions.duplicate(layout.id)
            } label: {
                HeadLabel(title: Branding.Copy.duplicate, symbol: "plus.square.on.square", compact: compact)
            }
            Button(action: actions.delete) {
                HeadLabel(title: Branding.Copy.delete, symbol: "trash", compact: compact)
            }
            .buttonStyle(.touch(.warning))
        }
        .buttonStyle(.touch)
    }

    /// The layout on a picture of its screen, its boxes changed the way a shape's are.
    private func board(_ layout: Layout) -> some View {
        let frame = RoundedRectangle(cornerRadius: 12, style: .continuous)
        var boxes = ShapesActions()
        boxes.edit = actions.reshape
        return ZStack {
            Wallpaper()
            if let editor = state.editor {
                SeatBoard(
                    editor: editor, apps: state.apps, icons: icons, appName: appName, actions: boxes,
                    ui: $ui.board, touched: takeKeys, cards: false,
                    note: { rule in
                        switch rule {
                        case .opening(_, let item):
                            return Branding.Copy.shows(Branding.Copy.itemName(item, appName: appName))
                        case .app(let bundleID, _):
                            return state.present.contains(bundleID)
                                ? Branding.Copy.appIsOpen : Branding.Copy.appWillOpen
                        case .inUse, .next, .empty, .kind:
                            return nil
                        }
                    }
                )
                .padding(DeskScreen.inset)
            }
        }
        .clipShape(frame)
        .overlay(frame.strokeBorder(Graphite.rim))
    }

    private func history(
        _ symbol: String, _ label: String, _ enabled: Bool, _ key: EventModifiers,
        change: @escaping (inout ShapeEditor) -> Void
    ) -> some View {
        Button {
            ui.seat = nil
            actions.reshape { editor in
                change(&editor)
                return nil
            }
        } label: {
            Image(systemName: symbol)
        }
        .buttonStyle(ToolButtonStyle())
        // While something is being typed, Command-Z belongs to the typing.
        .keyboardShortcut(isTyping ? nil : KeyboardShortcut("z", modifiers: key))
        .disabled(!enabled)
        .help(label)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func name(_ layout: Layout) -> some View {
        if Graphite.offscreen {
            Text(layout.name)
        } else {
            TextField(Branding.Copy.layoutName, text: Binding(get: { layout.name }, set: actions.rename))
                .textFieldStyle(.plain)
                .frame(maxWidth: 240)
                .focused($typing)
                .onSubmit { typing = false }
                .id(layout.id)
        }
    }

    /// The one line of news: a problem, or a delete that can be taken back.
    @ViewBuilder
    private var toast: some View {
        if let gone = state.deleted {
            HStack(spacing: 12) {
                Text(Branding.Copy.deleted(gone.name))
                Button(Branding.Copy.undo, action: actions.undoDelete).buttonStyle(AccentButtonStyle(height: 26))
                Button(action: actions.dismiss) { Image(systemName: "xmark") }
                    .buttonStyle(ToolButtonStyle())
                    .accessibilityLabel(Branding.Copy.close)
            }
            .padding(.leading, 14)
            .padding(6)
            .modifier(Raised(radius: 10))
            .padding(.bottom, TrayMetrics.height + 90)
        } else if let refusal = state.refusal {
            Text(Branding.Copy.refusal(refusal))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .modifier(Raised(radius: 10))
                .padding(.bottom, TrayMetrics.height + 90)
                .allowsHitTesting(false)
        } else if let message = state.message {
            Button(action: actions.dismiss) {
                Text(Branding.Copy.message(message))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.wash(10)))
            .modifier(Raised(radius: 10))
            .padding(.bottom, TrayMetrics.height + 90)
        }
    }

    private func appName(_ bundleID: String) -> String {
        state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }

    /// Shows what saving now would keep.
    private var empty: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            if let current = state.current {
                LayoutPicture(layout: current, icons: icons, appName: appName, named: true)
                    .frame(width: 520, height: 520 / max(aspect, 0.8))
                    .padding(.bottom, 10)
            }
            Text(Branding.Copy.layoutsEmptyTitle).font(.system(size: 20, weight: .semibold))
            Text(state.current == nil ? Branding.Copy.layoutsNoScreen : Branding.Copy.layoutsEmptyBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(Branding.Copy.importLayouts, action: actions.importFile)
                    .buttonStyle(QuietButtonStyle(height: 34))
                NewFromShape(shapes: shapes, choose: actions.newFrom) {
                    Text(Branding.Copy.newFromShape)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Graphite.hover))
                }
                Button(Branding.Copy.saveScreen, action: actions.saveScreen)
                    .buttonStyle(AccentButtonStyle(height: 34))
                    .disabled(state.current == nil)
                    .opacity(state.current == nil ? 0.4 : 1)
            }
            .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, Graphite.titleBand)
    }
}

/// Shown before a file adds anything: all it would open, with everything that needs agreement written out.
struct ImportCard: View {
    let plan: ImportPlan
    let actions: LayoutsActions
    let appName: (String) -> String

    var body: some View {
        let asking = plan.asking
        ZStack {
            Color.black.opacity(0.45)
                .onTapGesture(perform: actions.cancelImport)
            VStack(alignment: .leading, spacing: 14) {
                Text(Branding.Copy.importTitle(plan.layouts.count)).font(.system(size: 17, weight: .semibold))
                if plan.leftOut > 0 {
                    Text(Branding.Copy.leftOut(plan.leftOut)).foregroundStyle(Graphite.soft)
                }
                scrolling(asking)
                HStack(spacing: 8) {
                    Button(Branding.Copy.cancel, action: actions.cancelImport)
                        .buttonStyle(QuietButtonStyle(height: 30))
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    if !asking.isEmpty {
                        Button(Branding.Copy.addAndAllow) { actions.acceptImport(true) }
                            .buttonStyle(QuietButtonStyle(height: 30))
                    }
                    Button(asking.isEmpty ? Branding.Copy.addImported : Branding.Copy.addWithoutCommands) {
                        actions.acceptImport(false)
                    }
                    .buttonStyle(AccentButtonStyle(height: 30))
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 4)
            }
            .padding(20)
            .frame(width: 520)
            .modifier(Raised(radius: 14))
        }
    }

    /// A long file scrolls, and the count above it says how much there is to read.
    private func scrolling(_ asking: [OpenItem]) -> some View {
        let long = asking.count > 3 || plan.layouts.count > 4
        return VStack(alignment: .leading, spacing: 10) {
            if !asking.isEmpty {
                Text(Branding.Copy.asking(asking.count)).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Graphite.markText)
                Text(Branding.Copy.importWarning).fixedSize(horizontal: false, vertical: true)
            }
            if long, !Graphite.offscreen {
                ScrollView { contents(asking) }
                    .frame(height: 300)
                    .scrollIndicators(.visible)
            } else {
                contents(asking)
            }
        }
    }

    private func contents(_ asking: [OpenItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Every one in full: none may be hidden from the person allowing them.
            ForEach(Array(asking.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: item.symbol).foregroundStyle(Graphite.soft).frame(width: 16)
                    Text(item.text)
                        .font(.system(size: 12, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.desk))
            }
            ForEach(plan.layouts) { layout in
                VStack(alignment: .leading, spacing: 2) {
                    Text(layout.name).fontWeight(.semibold)
                    Text(summary(layout))
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.soft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }
        }
    }

    /// What a layout opens without asking.
    private func summary(_ layout: Layout) -> String {
        var apps = layout.seats.compactMap { $0 }
        var places: [String] = []
        for item in layout.items where !Layout.needsApproval(item) {
            if case .app(let app) = item { apps.append(app) } else { places.append(item.text) }
        }
        for (box, item) in layout.shows.sorted(by: { $0.key < $1.key }) {
            if let app = layout.seats[box] { places.append(Branding.Copy.shownInBox(item.text, appName(app))) }
        }
        return Branding.Copy.alsoImports(apps.map(appName), places)
    }
}

extension OpenItem {
    /// The item as it is written, for the person to read.
    var text: String {
        switch self {
        case .app(let bundleID): bundleID
        case .folder(let path), .file(let path): path
        case .web(let address): address.absoluteString
        case .command(let line): line
        }
    }
}

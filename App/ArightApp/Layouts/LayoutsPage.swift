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
    var allow: (OpenItem) -> Void = { _ in }
    var setHidesOthers: (Bool) -> Void = { _ in }
    var keep: (String, Bool) -> Void = { _, _ in }
    var record: () -> Void = {}
    var cancelImport: () -> Void = {}
    var acceptImport: (_ allowing: Bool) -> Void = { _ in }
    var clearShortcut: () -> Void = {}
    var undoDelete: () -> Void = {}
    var dismiss: () -> Void = {}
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
    /// The seat whose choices are open.
    var seat: Int?
    /// A web page or command being typed.
    var typing: OpenItemKind?
    var text = ""
}

/// Saved setups: the list, and the screen the open one makes.
struct LayoutsPage: View {
    let state: LayoutsScreen
    let icons: any IconProviding
    var actions: LayoutsActions
    var aspect: CGFloat
    var shortcut: ShortcutEntry

    @State private var ui: LayoutsUI

    init(
        state: LayoutsScreen, icons: any IconProviding, actions: LayoutsActions = LayoutsActions(),
        aspect: CGFloat = 1.55, ui: LayoutsUI = LayoutsUI(), shortcut: ShortcutEntry = ShortcutEntry()
    ) {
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
        .onExitCommand { ui.seat = nil }
        .overlay(alignment: .bottom) { toast }
        .overlay {
            if let plan = state.importing {
                ImportCard(plan: plan, actions: actions, appName: appName)
            }
        }
    }

    private func editor(_ layout: Layout) -> some View {
        StageFrame {
            list
        } head: {
            StageHead(note: Branding.Copy.savedOn(layout.screenName)) {
                name(layout)
            } actions: {
                Button(Branding.Copy.importLayouts, action: actions.importFile)
                    .buttonStyle(QuietButtonStyle(height: 30))
                Button(Branding.Copy.exportLayouts, action: actions.exportFile)
                    .buttonStyle(QuietButtonStyle(height: 30))
                Button(Branding.Copy.delete, action: actions.delete).buttonStyle(QuietButtonStyle(height: 30))
            }
        } stage: {
            ScreenStage(aspect: aspect) {
                LayoutPicture(
                    layout: layout, icons: icons, appName: appName, named: true, chosen: ui.seat,
                    choose: { ui.seat = ui.seat == $0 ? nil : $0 })
            }
        } controls: {
            HStack {
                Label(Branding.Copy.saved, systemImage: "checkmark")
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.soft)
                Spacer(minLength: 0)
                Button(Branding.Copy.openLayout) { actions.open(layout.id) }.buttonStyle(KeyButtonStyle())
            }
        } tray: {
            LayoutTray(layout: layout, appName: appName, actions: actions, ui: $ui)
        } side: {
            LayoutSide(
                layout: layout, state: state, icons: icons, appName: appName, actions: actions, shortcut: shortcut,
                ui: $ui)
        }
    }

    private var list: some View {
        ListColumn(title: Branding.Copy.yourLayouts) {
            ForEach(state.layouts) { layout in
                let on = layout.id == state.editing?.id
                ListRow(title: layout.name, note: summary(layout), on: on) {
                    actions.edit(layout.id)
                } lead: {
                    ShapeThumb(
                        seats: layout.partition.seats, on: on, hovered: false, size: CGSize(width: 36, height: 24)
                    )
                    .frame(width: 42, height: 30)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.shell))
                }
            }
            Button(action: actions.saveScreen) {
                NewRowLabel(title: Branding.Copy.saveScreen, note: Branding.Copy.saveScreenNote)
            }
            .buttonStyle(.plain)
            .disabled(state.current == nil)
            .opacity(state.current == nil ? 0.45 : 1)
            .help(state.current == nil ? Branding.Copy.layoutsNoScreen : "")
        }
    }

    private func summary(_ layout: Layout) -> String {
        let apps = Branding.Copy.appCount(layout.seats.compactMap { $0 }.count)
        guard let keys = state.shortcuts[layout.id] else { return apps }
        return "\(apps), \(keys.display.joined())"
    }

    @ViewBuilder
    private func name(_ layout: Layout) -> some View {
        if Graphite.offscreen {
            Text(layout.name)
        } else {
            TextField(Branding.Copy.layoutName, text: Binding(get: { layout.name }, set: actions.rename))
                .textFieldStyle(.plain)
                .frame(maxWidth: 240)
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
        } else if let message = state.message {
            Button(action: actions.dismiss) {
                Text(Branding.Copy.message(message))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
                Button(Branding.Copy.saveScreen, action: actions.saveScreen)
                    .buttonStyle(AccentButtonStyle(height: 34))
                    .disabled(state.current == nil)
                    .opacity(state.current == nil ? 0.4 : 1)
            }
            .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .panel()
        .padding([.horizontal, .bottom], Graphite.gutter)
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

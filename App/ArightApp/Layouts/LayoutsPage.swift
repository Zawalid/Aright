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

/// Saved setups, each shown as the screen it makes.
struct LayoutsPage: View {
    let state: LayoutsScreen
    let icons: any IconProviding
    var actions = LayoutsActions()
    var aspect: CGFloat = 1.55
    var ui = LayoutsUI()
    var shortcut = ShortcutEntry()

    private static let columns = 3

    var body: some View {
        VStack(spacing: 0) {
            if let layout = state.editing {
                LayoutEditorView(
                    layout: layout, state: state, icons: icons, appName: appName, actions: actions, aspect: aspect,
                    ui: ui, shortcut: shortcut
                )
                .id(layout.id)
            } else {
                header.frame(height: Graphite.headerHeight).padding(.horizontal, 16)
                if state.layouts.isEmpty { empty } else { grid }
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .overlay(alignment: .bottom) { toast }
        .overlay {
            if let plan = state.importing {
                ImportCard(plan: plan, actions: actions, appName: appName)
            }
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
            .padding(.bottom, 24)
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
            .padding(.bottom, 24)
        }
    }

    private func appName(_ bundleID: String) -> String {
        state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(Branding.Copy.pageLayouts).font(.system(size: 17, weight: .semibold))
            Spacer()
            Button(Branding.Copy.importLayouts, action: actions.importFile)
                .buttonStyle(QuietButtonStyle(height: 30))
            if !state.layouts.isEmpty {
                Button(Branding.Copy.exportLayouts, action: actions.exportFile)
                    .buttonStyle(QuietButtonStyle(height: 30))
                Button(Branding.Copy.saveScreen, action: actions.saveScreen)
                    .buttonStyle(AccentButtonStyle(height: 30))
                    .disabled(state.current == nil)
                    .help(state.current == nil ? Branding.Copy.layoutsNoScreen : "")
            }
        }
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
            Button(Branding.Copy.saveScreen, action: actions.saveScreen)
                .buttonStyle(AccentButtonStyle(height: 34))
                .disabled(state.current == nil)
                .opacity(state.current == nil ? 0.4 : 1)
                .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, Graphite.headerHeight)
    }

    private var grid: some View {
        let rows = stride(from: 0, to: state.layouts.count, by: Self.columns).map {
            Array(state.layouts.dropFirst($0).prefix(Self.columns))
        }
        let content = VStack(alignment: .leading, spacing: 30) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 22) {
                    ForEach(row) { card($0) }
                    ForEach(0..<(Self.columns - row.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        return Group {
            if Graphite.offscreen {
                VStack(spacing: 0) {
                    content
                    Spacer(minLength: 0)
                }
            } else {
                ScrollView { content }
            }
        }
    }

    private func card(_ layout: Layout) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                actions.edit(layout.id)
            } label: {
                LayoutPicture(layout: layout, icons: icons, appName: appName, named: true)
                    .aspectRatio(max(aspect, 0.8), contentMode: .fit)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(layout.name)
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(layout.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    HStack(spacing: 8) {
                        if let shortcut = state.shortcuts[layout.id] { Keycaps(keys: shortcut.display) }
                        ForEach(Array(layout.items.prefix(5).enumerated()), id: \.offset) { _, item in
                            Image(systemName: item.symbol).foregroundStyle(Graphite.soft)
                        }
                    }
                    .frame(height: 22)
                }
                Spacer(minLength: 0)
                Button(Branding.Copy.openLayout) { actions.open(layout.id) }
                    .buttonStyle(QuietButtonStyle(height: 28))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            Color.black.opacity(0.55)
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
                    .foregroundStyle(Graphite.mark)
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

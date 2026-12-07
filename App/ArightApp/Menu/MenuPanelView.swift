import ArightCore
import SwiftUI

struct MenuActions {
    var arrange: () -> Void = {}
    /// Arranges with a shape picked from the strip.
    var pick: (MapEntry) -> Void = { _ in }
    var putBack: () -> Void = {}
    var open: () -> Void = {}
    var quit: () -> Void = {}
    var openPermission: () -> Void = {}
    var openLayout: (UUID) -> Void = { _ in }
    var draw: () -> Void = {}
    var openLayouts: () -> Void = {}
    var setPreference: (AppPreference, WindowID) -> Void = { _, _ in }
    var toggleAutomation: (UUID) -> Void = { _ in }
    var tryAutomation: (UUID) -> Void = { _ in }
    var openAutomations: () -> Void = {}
    var reportProblem: () -> Void = {}
    var showUpdate: () -> Void = {}
}

/// A layout as the menu lists it.
struct MenuLayout: Identifiable {
    let id: UUID
    let name: String
    /// Unit rectangles.
    let seats: [CGRect]
    var keys: [String] = []
}

/// One thing of the panel that can be used, by pointer or by keys.
enum MenuItem: Hashable {
    case update, permission, arrange, putBack
    /// A place in the map of shapes.
    case shape(Int)
    case preference(AppPreference)
    /// An ignored app, by one of its windows.
    case include(WindowID)
    case layout(UUID)
    case moreLayouts
    case automation(UUID)
    case moreAutomations
    case draw, open, report, quit
}

/// What is pointed at or chosen in the panel.
struct MenuUI: Equatable {
    /// The shape under the pointer.
    var peek: Int?
    /// Where the arrow keys are.
    var chosen: MenuGrid.Place?
}

/// The menu bar panel: separate tiles floating under the icon. A small picture of the screen with the shapes to
/// arrange it, the two keys, the window in use, the layouts, the automations, and the way into the app.
struct MenuPanelView: View {
    static let width: CGFloat = 320
    static let mostShapes = 5
    static let mostLayouts = 6
    static let mostAutomations = 4

    let state: CanvasState?
    var icons: any IconProviding
    var actions = MenuActions()
    var keys = Branding.standardKeys
    var layouts: [MenuLayout] = []
    var automations: [Automation] = []
    var drawKeys: [String] = []
    /// A newer version that was found and not looked at yet.
    var update: String?

    @State var ui = MenuUI()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 9) {
            if let update { updateTile(update).dealt(0) }
            if state?.trusted == false {
                permissionTile.dealt(0)
            } else {
                screenTile.dealt(0)
                keyRow.dealt(1)
                if lead != nil || !ignored.isEmpty { windowTile.dealt(2) }
                if !layouts.isEmpty { layoutsTile.dealt(3) }
                if !automations.isEmpty { automationsTile.dealt(4) }
            }
            footer.dealt(5)
        }
        .frame(width: Self.width)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear { focused = true }
        .onKeyPress(.upArrow) { step(.up) }
        .onKeyPress(.downArrow) { step(.down) }
        .onKeyPress(.leftArrow) { step(.left) }
        .onKeyPress(.rightArrow) { step(.right) }
        .onKeyPress(.return) { press() }
        .onKeyPress(.space) { press() }
    }

    // MARK: What is there

    var lead: CanvasSeat? { state?.seats.first }

    var ignored: [ManagedWindow] { state.map(MenuBoard.ignored) ?? [] }

    var shapes: [Int] {
        guard let state, !state.seats.isEmpty else { return [] }
        return Desk.strip(state, limit: Self.mostShapes)
    }

    /// The layouts with a tile of their own; with more than fit, the last place says how many are left.
    var shownLayouts: [MenuLayout] {
        Array(layouts.prefix(layouts.count > Self.mostLayouts ? Self.mostLayouts - 1 : Self.mostLayouts))
    }

    /// Two or four sit as pairs, so that none is left alone on a row.
    var layoutColumns: Int { layouts.count == 2 || layouts.count == 4 ? 2 : 3 }

    var shownAutomations: [Automation] { Array(automations.prefix(Self.mostAutomations)) }

    /// The shape the small screen shows in place of the plan.
    var peeked: Int? {
        if let peek = ui.peek { return peek }
        if case .shape(let index) = chosenItem { return index }
        return nil
    }

    // MARK: Keys

    /// Everything that can be used, row by row, as the arrow keys go through it.
    private var rows: [[MenuItem]] {
        var rows: [[MenuItem]] = []
        if update != nil { rows.append([.update]) }
        if state?.trusted == false {
            rows.append([.permission])
        } else {
            rows.append(shapes.map(MenuItem.shape))
            rows.append([.arrange, .putBack])
            if lead != nil { rows.append(AppPreference.allCases.map(MenuItem.preference)) }
            rows.append(ignored.map { .include($0.id) })
            var tiles = shownLayouts.map { MenuItem.layout($0.id) }
            if layouts.count > shownLayouts.count { tiles.append(.moreLayouts) }
            rows += stride(from: 0, to: tiles.count, by: layoutColumns).map {
                Array(tiles[$0..<min($0 + layoutColumns, tiles.count)])
            }
            rows += shownAutomations.map { [.automation($0.id)] }
            if automations.count > shownAutomations.count { rows.append([.moreAutomations]) }
        }
        rows.append([.draw, .open, .report, .quit])
        return rows.filter { !$0.isEmpty }
    }

    private func enabled(_ item: MenuItem) -> Bool {
        switch item {
        case .arrange: state?.seats.isEmpty == false
        case .putBack: state?.canPutBack == true
        case .automation(let id): automations.first { $0.id == id }?.steps.isEmpty == false
        default: true
        }
    }

    private var chosenItem: MenuItem? {
        guard let place = ui.chosen else { return nil }
        let rows = rows
        guard rows.indices.contains(place.row), rows[place.row].indices.contains(place.column) else { return nil }
        return rows[place.row][place.column]
    }

    func isChosen(_ item: MenuItem) -> Bool { chosenItem == item }

    private func step(_ move: MenuGrid.Move) -> KeyPress.Result {
        ui.peek = nil
        ui.chosen = MenuGrid.move(from: ui.chosen, move, in: rows.map { $0.map(enabled) })
        return .handled
    }

    /// Return uses what is chosen, and with nothing chosen arranges.
    private func press() -> KeyPress.Result {
        let item = chosenItem ?? (state?.trusted == false ? .permission : .arrange)
        guard enabled(item) else { return .ignored }
        use(item)
        return .handled
    }

    func use(_ item: MenuItem) {
        switch item {
        case .update: actions.showUpdate()
        case .permission: actions.openPermission()
        case .arrange: actions.arrange()
        case .putBack: actions.putBack()
        case .shape(let index):
            if let entries = state?.map?.entries, entries.indices.contains(index) { actions.pick(entries[index]) }
        case .preference(let preference):
            if let lead { actions.setPreference(preference, lead.id) }
        case .include(let window): actions.setPreference(.either, window)
        case .layout(let id): actions.openLayout(id)
        case .moreLayouts: actions.openLayouts()
        // By keys an automation is switched, as its switch is what the row is about.
        case .automation(let id): actions.toggleAutomation(id)
        case .moreAutomations: actions.openAutomations()
        case .draw: actions.draw()
        case .open: actions.open()
        case .report: actions.reportProblem()
        case .quit: actions.quit()
        }
    }
}

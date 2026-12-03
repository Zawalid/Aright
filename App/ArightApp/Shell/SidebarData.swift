import ArightCore
import Foundation

/// What the sidebar lists, and what is on show.
struct SidebarData {
    var layouts: [Layout] = []
    var automations: [Automation] = []
    var shapes: [UserShape] = []
    /// Found by searching only; the Apps page lists them.
    var apps: [AppRow] = []
    /// The thing of the sidebar open on the page that is shown.
    var shown: SidebarTarget?
    /// The keys of those that have some.
    var shortcuts: [SidebarTarget: [String]] = [:]
    /// What a new automation can be started by.
    var starters: [Trigger] = []
    /// Whether there are windows to save as a layout.
    var canSaveScreen = true
    var status = ShellStatus.ready

    /// The things of one section, in its order.
    func entries(_ kind: SidebarKind) -> [SidebarEntry] {
        switch kind {
        case .layouts: layouts.map { SidebarEntry(target: .layout($0.id), name: $0.name) }
        case .automations: automations.map { SidebarEntry(target: .automation($0.id), name: $0.name) }
        case .shapes: shapes.map { SidebarEntry(target: .shape($0.id), name: $0.name) }
        }
    }

    /// Everything that can be searched for.
    var everything: [SidebarEntry] {
        SidebarKind.allCases.flatMap(entries)
            + apps.map { SidebarEntry(target: .app($0.bundleID), name: $0.name) }
            + GeneralSection.allCases.map { SidebarEntry(target: .part($0.title), name: $0.title) }
    }
}

extension SidebarKind {
    var page: Page {
        switch self {
        case .layouts: .layouts
        case .automations: .automations
        case .shapes: .shapes
        }
    }
}

/// What the sidebar can ask for.
struct SidebarActions {
    var choose: (Page) -> Void = { _ in }
    /// Goes to a thing on its page.
    var open: (SidebarTarget) -> Void = { _ in }
    /// Opens a layout, arranges with a shape or tries an automation.
    var run: (SidebarTarget) -> Void = { _ in }
    var rename: (SidebarTarget, String) -> Void = { _, _ in }
    var duplicate: (SidebarTarget) -> Void = { _ in }
    var delete: (SidebarTarget) -> Void = { _ in }
    var export: (SidebarTarget) -> Void = { _ in }
    /// Moves one up (-1) or down (1).
    var shift: (SidebarTarget, Int) -> Void = { _, _ in }
    /// Puts one where another of its section is.
    var move: (SidebarKind, UUID, UUID) -> Void = { _, _, _ in }
    var toggle: (UUID) -> Void = { _ in }
    var keepAsShape: (UUID) -> Void = { _ in }
    var turnShape: (UUID) -> Void = { _ in }
    var saveScreen: () -> Void = {}
    var newFromShape: (UserShape) -> Void = { _ in }
    var importLayouts: () -> Void = {}
    var newAutomation: (Trigger) -> Void = { _ in }
    var importAutomation: () -> Void = {}
    var newShape: () -> Void = {}
    var drawShape: () -> Void = {}
    var importShapes: () -> Void = {}
    /// A search has begun, so what is searched should be up to date.
    var searching: () -> Void = {}
    var fix: () -> Void = {}
}

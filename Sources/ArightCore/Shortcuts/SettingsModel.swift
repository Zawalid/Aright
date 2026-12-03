import CoreGraphics
import Foundation
import Observation

/// Where shortcuts are really registered with the system.
@MainActor
public protocol ShortcutRegistrar: AnyObject {
    /// False when the system refuses, usually because another app has the keys.
    func bind(_ shortcut: Shortcut, to action: ShortcutAction) -> Bool
    func unbind(_ action: ShortcutAction)
    /// Gives every key up for a moment, so that new ones can be typed.
    func suspend()
    /// Takes the keys back, and says which ones can no longer be had.
    func resume() -> [ShortcutAction]
}

public enum LoginState: Equatable, Sendable {
    case off, on
    /// Switched on, waiting for the person to allow it in System Settings.
    case needsApproval
    /// It cannot be used from where the app is.
    case unavailable
}

@MainActor
public protocol LoginItem: AnyObject {
    var state: LoginState { get }
    func set(_ on: Bool) -> Bool
}

/// One line of the shortcuts list.
public struct ShortcutLine: Equatable, Sendable {
    public let action: ShortcutAction
    /// The name of a person's shape, layout or automation; nil for Aright's own actions.
    public let name: String?
    public let shortcut: Shortcut?
    /// The system refused it, so it does nothing until changed.
    public let isTaken: Bool
}

/// The arranging choices as they are to begin with.
private enum Usual {
    static let windowsPerScreen = 4
    static let gap: CGFloat = 4
    static let holdTime: TimeInterval = 0.25
    static let animates = true
    static let showsMap = true
}

/// The state behind the Settings page.
@MainActor
@Observable
public final class SettingsModel {
    public private(set) var rows: [ShortcutLine] = []
    /// The action waiting for keys.
    public private(set) var listening: ShortcutAction?
    public private(set) var refusal: ShortcutRefusal?
    public private(set) var windowsPerScreen = 4
    public private(set) var gap: CGFloat = 4
    public private(set) var holdTime: TimeInterval = 0.25
    public private(set) var animates = true
    public private(set) var showsMap = true
    public private(set) var showsDockIcon = false
    public private(set) var appearance = AppearanceChoice.matchMac
    public private(set) var surface = SurfaceChoice.glass
    public private(set) var login = LoginState.off
    public private(set) var loginFailed = false

    private let store: any ChoiceStore
    private let shapes: any ShapeProviding
    private let layouts: any LayoutProviding
    private let automations: any AutomationProviding
    /// Keys of shapes and layouts deleted while the app has run, for when one is brought back.
    private var parked: [ShortcutAction: Shortcut] = [:]
    private let keys: any ShortcutRegistrar
    private let loginItem: any LoginItem
    private let changed: @Sendable () async -> Void
    private let dockChanged: (Bool) -> Void
    private let appearanceChanged: (AppearanceChoice) -> Void
    private let surfaceChanged: (SurfaceChoice) -> Void
    /// Actions whose shortcut the system refused.
    private var taken: Set<ShortcutAction> = []

    public init(
        store: any ChoiceStore, shapes: any ShapeProviding, layouts: any LayoutProviding = NoLayouts(),
        automations: any AutomationProviding = NoAutomations(), keys: any ShortcutRegistrar, login: any LoginItem,
        dockChanged: @escaping (Bool) -> Void = { _ in },
        appearanceChanged: @escaping (AppearanceChoice) -> Void = { _ in },
        surfaceChanged: @escaping (SurfaceChoice) -> Void = { _ in },
        changed: @escaping @Sendable () async -> Void = {}
    ) {
        self.appearanceChanged = appearanceChanged
        self.surfaceChanged = surfaceChanged
        self.store = store
        self.shapes = shapes
        self.layouts = layouts
        self.automations = automations
        self.keys = keys
        loginItem = login
        self.dockChanged = dockChanged
        self.changed = changed
        read()
    }

    /// The shortcut of an action, as it is now.
    public func shortcut(for action: ShortcutAction) -> Shortcut? {
        rows.first { $0.action == action }?.shortcut
    }

    /// Registers the whole book, at launch. Returns the actions the system refused.
    public func bindAll() -> [ShortcutAction] {
        refresh()
        let book = store.shortcuts
        let refused = book.actions.filter { action in
            book[action].map { !keys.bind($0, to: action) } ?? false
        }
        taken = Set(refused)
        read()
        return refused
    }

    /// Takes the keys and choices up afresh, after everything saved was replaced.
    public func reload() {
        cancelRecording()
        for row in rows { keys.unbind(row.action) }
        parked = [:]
        taken = []
        _ = bindAll()
    }

    /// Reads everything again, dropping the shortcuts of shapes and layouts that are gone, and giving them back to
    /// those that returned.
    public func refresh() {
        var book = store.shortcuts
        for action in book.actions where !exists(action) {
            parked[action] = book[action]
            keys.unbind(action)
        }
        book.forget(missing: exists)
        for (action, shortcut) in parked where exists(action) {
            parked[action] = nil
            guard book.set(shortcut, for: action) == nil else { continue }
            // While a shortcut is being typed the keys are given up; they are all taken again after.
            if keys.bind(shortcut, to: action) { taken.remove(action) } else { taken.insert(action) }
        }
        if book != store.shortcuts { store.shortcuts = book }
        read()
    }

    /// Whether what the action belongs to is still there, or cannot be known.
    private func exists(_ action: ShortcutAction) -> Bool {
        switch action {
        case .arrange, .putBack, .draw: true
        case .shape(let id): shapes.shapes.contains { $0.id == id }
        case .layout(let id):
            layouts.layouts.contains { $0.id == id } || (!layouts.isComplete && !layouts.removed.contains(id))
        case .automation(let id):
            keyed.contains { $0.id == id } || (!automations.isComplete && !automations.removed.contains(id))
        }
    }

    /// The automations that keys start. One started by something else has no use for them.
    private var keyed: [Automation] { automations.automations.filter { $0.trigger == .shortcut } }

    public func record(_ action: ShortcutAction) {
        if listening == nil { keys.suspend() }
        listening = action
        refusal = nil
    }

    /// The keys typed while listening.
    public func capture(_ shortcut: Shortcut) {
        guard let action = listening else { return }
        // Deleted while it waited for keys.
        if !exists(action) {
            cancelRecording()
            refresh()
            return
        }
        var book = store.shortcuts
        let old = book[action]
        if let refused = book.set(shortcut, for: action) {
            refusal = refused
            return
        }
        taken.formUnion(keys.resume())
        keys.unbind(action)
        guard keys.bind(shortcut, to: action) else {
            if let old, !keys.bind(old, to: action) { taken.insert(action) }
            keys.suspend()
            refusal = .taken
            read()
            return
        }
        taken.remove(action)
        store.shortcuts = book
        listening = nil
        refusal = nil
        read()
    }

    public func cancelRecording() {
        guard listening != nil else { return }
        listening = nil
        refusal = nil
        taken.formUnion(keys.resume())
        read()
    }

    public func clear(_ action: ShortcutAction) {
        var book = store.shortcuts
        guard book.set(nil, for: action) == nil else { return }
        keys.unbind(action)
        taken.remove(action)
        store.shortcuts = book
        read()
    }

    public func setWindowsPerScreen(_ count: Int) {
        store.windowsPerScreen = count
        apply()
    }

    public func setGap(_ gap: CGFloat) {
        store.gap = gap
        apply()
    }

    public func setHoldTime(_ time: TimeInterval) {
        store.holdTime = time
        read()
    }

    public func setAnimates(_ on: Bool) {
        store.animates = on
        read()
    }

    public func setShowsMap(_ on: Bool) {
        store.showsMap = on
        read()
    }

    public func setShowsDockIcon(_ on: Bool) {
        store.showsDockIcon = on
        read()
        dockChanged(on)
    }

    public func setAppearance(_ choice: AppearanceChoice) {
        store.appearance = choice
        read()
        appearanceChanged(choice)
    }

    public func setSurface(_ choice: SurfaceChoice) {
        store.surface = choice
        read()
        surfaceChanged(choice)
    }

    public func setOpensAtLogin(_ on: Bool) {
        loginFailed = !loginItem.set(on)
        login = loginItem.state
    }

    /// Where a first press would put as many windows as a screen takes, on a screen with this usable area.
    public func sample(in area: CGRect) -> [CGRect] {
        let count = windowsPerScreen
        let windows = (1...count).map { number in
            ManagedWindow(id: WindowID(raw: UInt32(number)), bundleID: "", appName: "", title: "", frame: .zero)
        }
        let orientation = Orientation(area: area)
        let preferred = store.preferredShape(count: count, orientation: orientation)?.builtInID
        guard let shape = ShapeCatalog.shapes(count: count, orientation: orientation, preferred: preferred).first
        else { return [] }
        let arrangement = Planner.arrange(
            PlanRequest(
                seated: windows, preferences: [:], area: area, shape: shape, gap: gap,
                mainShare: store.mainShare(count: count), sizes: store.shapeSizes(for: shape)))
        return arrangement.placements.sorted { $0.seat < $1.seat }.map(\.frame)
    }

    /// Whether how a press arranges is as it was to begin with.
    public var isUsualArranging: Bool {
        windowsPerScreen == Usual.windowsPerScreen && gap == Usual.gap && holdTime == Usual.holdTime
            && animates == Usual.animates && showsMap == Usual.showsMap
    }

    public func resetArranging() {
        store.windowsPerScreen = Usual.windowsPerScreen
        store.gap = Usual.gap
        store.holdTime = Usual.holdTime
        store.animates = Usual.animates
        store.showsMap = Usual.showsMap
        apply()
    }

    private static let own: [ShortcutAction] = [.arrange, .putBack, .draw]

    /// Whether Aright's own shortcuts are the ones it came with.
    public var hasUsualKeys: Bool {
        Self.own.allSatisfy { shortcut(for: $0) == ShortcutBook.standard[$0] }
    }

    /// Gives Aright's own actions the keys they came with. Keys since given to something of the person's stay there.
    public func resetKeys() {
        cancelRecording()
        let before = store.shortcuts
        var book = before
        // Cleared first, so that keys swapped among the three do not stand in each other's way.
        _ = book.set(nil, for: .putBack)
        _ = book.set(nil, for: .draw)
        for action in Self.own {
            if let usual = ShortcutBook.standard[action] { _ = book.set(usual, for: action) }
        }
        for action in Self.own where book[action] == nil {
            if let old = before[action] { _ = book.set(old, for: action) }
        }
        let moved = Self.own.filter { book[$0] != before[$0] }
        for action in moved { keys.unbind(action) }
        for action in moved {
            guard let shortcut = book[action] else { continue }
            if keys.bind(shortcut, to: action) { taken.remove(action) } else { taken.insert(action) }
        }
        store.shortcuts = book
        read()
    }

    /// A change that alters what the next press does.
    private func apply() {
        read()
        let changed = self.changed
        Task { await changed() }
    }

    private func read() {
        windowsPerScreen = store.windowsPerScreen
        gap = store.gap
        holdTime = store.holdTime
        animates = store.animates
        showsMap = store.showsMap
        showsDockIcon = store.showsDockIcon
        appearance = store.appearance
        surface = store.surface
        login = loginItem.state
        let book = store.shortcuts
        let fixed = Self.own.map {
            ShortcutLine(action: $0, name: nil, shortcut: book[$0], isTaken: taken.contains($0))
        }
        let line = { (action: ShortcutAction, name: String) in
            ShortcutLine(action: action, name: name, shortcut: book[action], isTaken: self.taken.contains(action))
        }
        rows =
            fixed + shapes.shapes.map { line(.shape($0.id), $0.name) }
            + layouts.layouts.map { line(.layout($0.id), $0.name) }
            + keyed.map { line(.automation($0.id), $0.name) }
    }
}

import CoreGraphics
import Foundation

/// Which colours the app draws itself in.
public enum AppearanceChoice: String, Codable, CaseIterable, Sendable {
    case matchMac, light, dark
}

/// What the app's windows and tiles are made of: see through, or opaque.
public enum SurfaceChoice: String, Codable, CaseIterable, Sendable {
    case glass, solid
}

/// Every saved choice as it was saved, with nothing where nothing was chosen, for backups.
public struct Choices: Codable, Equatable, Sendable {
    var preferences: [String: AppPreference]?
    var kinds: [String: String]?
    var homes: [String: String]?
    var minimums: [String: CGSize]?
    var shapes: [String: ShapeRef]?
    var shapeSizes: [String: [String: [CGFloat]]]?
    var mainShares: [String: CGFloat]?
    var gap: CGFloat?
    var animates: Bool?
    var windowsPerScreen: Int?
    var holdTime: TimeInterval?
    var shortcuts: ShortcutBook?
    var showsMap: Bool?
    var showsDockIcon: Bool?
    var appearance: AppearanceChoice?
    var surface: SurfaceChoice?
}

/// What the person chose, and what Aright learned about their apps.
public protocol ChoiceStore: AnyObject, Sendable {
    /// The saved preference, else the starting guess.
    func preference(for bundleID: String) -> AppPreference
    /// Nil goes back to the guess.
    func setPreference(_ value: AppPreference?, for bundleID: String)
    var savedPreferences: [String: AppPreference] { get }
    /// The saved kind, else the starting guess. An app may have none.
    func kind(for bundleID: String) -> AppKind?
    /// Nil goes back to the guess; `.some(nil)` says it has no kind.
    func setKind(_ kind: AppKind??, for bundleID: String)
    /// What the person chose, nil meaning no kind.
    var savedKinds: [String: AppKind?] { get }
    /// The name of the screen the app's windows are always arranged on.
    func homeScreen(for bundleID: String) -> String?
    /// Nil leaves them wherever they are.
    func setHomeScreen(_ name: String?, for bundleID: String)
    var savedHomes: [String: String] { get }
    func preferredShape(count: Int, orientation: Orientation) -> ShapeRef?
    func setPreferredShape(_ shape: ShapeRef, count: Int, orientation: Orientation)
    /// Goes back to the usual first shape for that many windows.
    func clearPreferredShape(count: Int, orientation: Orientation)
    func resetShapes()
    /// The shares the person gave the splits of a built in shape, by `LayoutNode.key`.
    func shapeSizes(for shape: ShapeID) -> [String: [CGFloat]]
    /// Nil goes back to the shape's own.
    func setShapeSizes(_ sizes: [String: [CGFloat]]?, for shape: ShapeID)
    func minimumSize(for bundleID: String) -> CGSize?
    /// Keeps the larger of each dimension.
    func learnMinimum(_ size: CGSize, for bundleID: String)
    /// Lowers a learned size that a window has since been seen to go under.
    func relaxMinimum(to size: CGSize, for bundleID: String)
    /// Forgets the learned size, to be learned again.
    func forgetMinimum(for bundleID: String)
    /// Points between windows, 0 to 24.
    var gap: CGFloat { get set }
    var animates: Bool { get set }
    /// How many windows a press seats on one screen, 3 to 6.
    var windowsPerScreen: Int { get set }
    /// Seconds the shortcut is held before aim opens, 0.15 to 0.6.
    var holdTime: TimeInterval { get set }
    var shortcuts: ShortcutBook { get set }
    /// Whether the small shape map shows after a press.
    var showsMap: Bool { get set }
    var showsDockIcon: Bool { get set }
    var appearance: AppearanceChoice { get set }
    var surface: SurfaceChoice { get set }
    var choices: Choices { get }
    /// Puts these in place of every choice. Whether the first run is over stays as it is.
    func replace(_ choices: Choices)
    /// Whether the first run is over.
    var isWelcomed: Bool { get set }
    /// The big seat's share of the width for a number of seated windows, 0.5 to 0.8.
    func mainShare(count: Int) -> CGFloat
    func setMainShare(_ share: CGFloat, count: Int)
}

/// `UserDefaults` is thread safe; the lock makes each read-then-write one step.
public final class DefaultsStore: ChoiceStore, @unchecked Sendable {
    private enum Key {
        static let preferences = "preferences"
        static let shapes = "shapes"
        static let kinds = "kinds"
        static let homes = "homes"
        static let minimums = "minimums"
        static let gap = "gap"
        static let animates = "animates"
        static let mainShares = "mainShares"
        static let shapeSizes = "shapeSizes"
        static let windowsPerScreen = "windowsPerScreen"
        static let holdTime = "holdTime"
        static let shortcuts = "shortcuts"
        static let showsMap = "showsMap"
        static let showsDockIcon = "showsDockIcon"
        static let welcomed = "welcomed"
        static let appearance = "appearance"
        static let surface = "surface"
    }

    private let defaults: UserDefaults
    private let lock = NSRecursiveLock()

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public var choices: Choices {
        lock.withLock {
            Choices(
                preferences: read(Key.preferences), kinds: read(Key.kinds), homes: read(Key.homes),
                minimums: read(Key.minimums), shapes: read(Key.shapes), shapeSizes: read(Key.shapeSizes),
                mainShares: read(Key.mainShares), gap: read(Key.gap), animates: read(Key.animates),
                windowsPerScreen: read(Key.windowsPerScreen), holdTime: read(Key.holdTime),
                shortcuts: read(Key.shortcuts), showsMap: read(Key.showsMap),
                showsDockIcon: read(Key.showsDockIcon), appearance: read(Key.appearance), surface: read(Key.surface))
        }
    }

    public func replace(_ choices: Choices) {
        lock.withLock {
            func put(_ value: (some Encodable)?, _ key: String) {
                if let value { write(value, key) } else { defaults.removeObject(forKey: key) }
            }
            put(choices.preferences, Key.preferences)
            put(choices.kinds, Key.kinds)
            put(choices.homes, Key.homes)
            put(choices.minimums, Key.minimums)
            put(choices.shapes, Key.shapes)
            put(choices.shapeSizes, Key.shapeSizes)
            put(choices.mainShares, Key.mainShares)
            put(choices.gap, Key.gap)
            put(choices.animates, Key.animates)
            put(choices.windowsPerScreen, Key.windowsPerScreen)
            put(choices.holdTime, Key.holdTime)
            put(choices.shortcuts, Key.shortcuts)
            put(choices.showsMap, Key.showsMap)
            put(choices.showsDockIcon, Key.showsDockIcon)
            put(choices.appearance, Key.appearance)
            put(choices.surface, Key.surface)
        }
    }

    public func preference(for bundleID: String) -> AppPreference {
        savedPreferences[bundleID] ?? DefaultPreferences.guess(bundleID: bundleID)
    }

    public func setPreference(_ value: AppPreference?, for bundleID: String) {
        lock.withLock {
            var all = savedPreferences
            all[bundleID] = value
            write(all, Key.preferences)
        }
    }

    public var savedPreferences: [String: AppPreference] {
        lock.withLock { read(Key.preferences) ?? [:] }
    }

    public func kind(for bundleID: String) -> AppKind? {
        // A saved name that is no kind any more is no choice at all.
        if let saved = lock.withLock({ kinds[bundleID] }), saved.isEmpty || AppKind(rawValue: saved) != nil {
            return AppKind(rawValue: saved)
        }
        return AppKind.guess(bundleID: bundleID)
    }

    public func setKind(_ kind: AppKind??, for bundleID: String) {
        lock.withLock {
            var all = kinds
            // An empty name stands for "no kind", which a missing entry cannot say.
            all[bundleID] = kind.map { $0?.rawValue ?? "" }
            write(all, Key.kinds)
        }
    }

    public var savedKinds: [String: AppKind?] {
        lock.withLock { kinds.mapValues { AppKind(rawValue: $0) } }
    }

    public func homeScreen(for bundleID: String) -> String? {
        savedHomes[bundleID]
    }

    public func setHomeScreen(_ name: String?, for bundleID: String) {
        lock.withLock {
            var all = savedHomes
            all[bundleID] = name
            write(all, Key.homes)
        }
    }

    public var savedHomes: [String: String] {
        lock.withLock { read(Key.homes) ?? [:] }
    }

    public func preferredShape(count: Int, orientation: Orientation) -> ShapeRef? {
        lock.withLock { shapes[shapeKey(count, orientation)] }
    }

    public func setPreferredShape(_ shape: ShapeRef, count: Int, orientation: Orientation) {
        lock.withLock {
            var all = shapes
            all[shapeKey(count, orientation)] = shape
            write(all, Key.shapes)
        }
    }

    public func clearPreferredShape(count: Int, orientation: Orientation) {
        lock.withLock {
            var all = shapes
            all[shapeKey(count, orientation)] = nil
            write(all, Key.shapes)
        }
    }

    public func resetShapes() {
        lock.withLock { defaults.removeObject(forKey: Key.shapes) }
    }

    public func shapeSizes(for shape: ShapeID) -> [String: [CGFloat]] {
        lock.withLock { Self.usable(allSizes[shape.rawValue] ?? [:]) }
    }

    public func setShapeSizes(_ sizes: [String: [CGFloat]]?, for shape: ShapeID) {
        lock.withLock {
            var all = allSizes
            let kept = sizes.map(Self.usable) ?? [:]
            all[shape.rawValue] = kept.isEmpty ? nil : kept
            write(all, Key.shapeSizes)
        }
    }

    /// Only what could be used: a split written the way splits are, with shares that make a whole.
    private static func usable(_ sizes: [String: [CGFloat]]) -> [String: [CGFloat]] {
        sizes.filter { key, shares in
            let steps = key.split(separator: ".", omittingEmptySubsequences: false)
            return steps.first == "r" && steps.dropFirst().allSatisfy { Int($0) != nil }
                && LayoutNode.usable(shares, count: shares.count) && shares.count >= 2
        }
    }

    public func minimumSize(for bundleID: String) -> CGSize? {
        lock.withLock { minimums[bundleID] }
    }

    public func learnMinimum(_ size: CGSize, for bundleID: String) {
        lock.withLock {
            var all = minimums
            let known = all[bundleID] ?? .zero
            all[bundleID] = CGSize(width: max(known.width, size.width), height: max(known.height, size.height))
            write(all, Key.minimums)
        }
    }

    public func forgetMinimum(for bundleID: String) {
        lock.withLock {
            var all = minimums
            all[bundleID] = nil
            write(all, Key.minimums)
        }
    }

    public func relaxMinimum(to size: CGSize, for bundleID: String) {
        lock.withLock {
            var all = minimums
            guard let known = all[bundleID], size.width > 0, size.height > 0 else { return }
            let lower = CGSize(width: min(known.width, size.width), height: min(known.height, size.height))
            guard lower != known else { return }
            all[bundleID] = lower
            write(all, Key.minimums)
        }
    }

    public var gap: CGFloat {
        get { lock.withLock { min(max(read(Key.gap) ?? 4, 0), 24) } }
        set { lock.withLock { write(min(max(newValue, 0), 24), Key.gap) } }
    }

    public var animates: Bool {
        get { lock.withLock { read(Key.animates) ?? true } }
        set { lock.withLock { write(newValue, Key.animates) } }
    }

    public var windowsPerScreen: Int {
        get { lock.withLock { min(max(read(Key.windowsPerScreen) ?? 4, 3), 6) } }
        set { lock.withLock { write(min(max(newValue, 3), 6), Key.windowsPerScreen) } }
    }

    public var holdTime: TimeInterval {
        get { lock.withLock { min(max(read(Key.holdTime) ?? 0.25, 0.15), 0.6) } }
        set { lock.withLock { write(min(max(newValue, 0.15), 0.6), Key.holdTime) } }
    }

    public var shortcuts: ShortcutBook {
        get { lock.withLock { read(Key.shortcuts) ?? .standard } }
        set { lock.withLock { write(newValue, Key.shortcuts) } }
    }

    public var showsMap: Bool {
        get { lock.withLock { read(Key.showsMap) ?? true } }
        set { lock.withLock { write(newValue, Key.showsMap) } }
    }

    public var isWelcomed: Bool {
        get { lock.withLock { read(Key.welcomed) ?? false } }
        set { lock.withLock { write(newValue, Key.welcomed) } }
    }

    public var showsDockIcon: Bool {
        get { lock.withLock { read(Key.showsDockIcon) ?? false } }
        set { lock.withLock { write(newValue, Key.showsDockIcon) } }
    }

    public var appearance: AppearanceChoice {
        get { lock.withLock { read(Key.appearance) ?? .matchMac } }
        set { lock.withLock { write(newValue, Key.appearance) } }
    }

    public var surface: SurfaceChoice {
        get { lock.withLock { read(Key.surface) ?? .glass } }
        set { lock.withLock { write(newValue, Key.surface) } }
    }

    public func mainShare(count: Int) -> CGFloat {
        lock.withLock { clamped(mainShares["\(count)"] ?? Planner.defaultMainShare) }
    }

    public func setMainShare(_ share: CGFloat, count: Int) {
        lock.withLock {
            var all = mainShares
            all["\(count)"] = clamped(share)
            write(all, Key.mainShares)
        }
    }

    private func clamped(_ share: CGFloat) -> CGFloat {
        min(max(share, 0.5), 0.8)
    }

    private var mainShares: [String: CGFloat] { read(Key.mainShares) ?? [:] }
    private var allSizes: [String: [String: [CGFloat]]] { read(Key.shapeSizes) ?? [:] }
    private var shapes: [String: ShapeRef] { read(Key.shapes) ?? [:] }
    private var kinds: [String: String] { read(Key.kinds) ?? [:] }
    private var minimums: [String: CGSize] { read(Key.minimums) ?? [:] }

    private func shapeKey(_ count: Int, _ orientation: Orientation) -> String {
        "\(count)-\(orientation.rawValue)"
    }

    private func read<Value: Decodable>(_ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    private func write<Value: Encodable>(_ value: Value, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

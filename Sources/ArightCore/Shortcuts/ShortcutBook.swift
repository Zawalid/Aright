import Foundation

/// Something a shortcut can do.
public enum ShortcutAction: Hashable, Sendable, Codable {
    case arrange, putBack, draw
    case shape(UUID)
    case layout(UUID)
    case automation(UUID)
}

public enum ShortcutRefusal: Equatable, Sendable {
    /// Without Control, or Command with Option, it would take keys that type or that the app in front uses.
    case needsModifier
    case usedBy(ShortcutAction)
    /// Holding the arrange shortcut uses this one to aim.
    case reserved
    /// Another app has it.
    case taken
    /// Arrange cannot be without a shortcut.
    case required
}

/// Every shortcut Aright has, with the rules that keep them apart.
public struct ShortcutBook: Equatable, Sendable, Codable {
    private struct Entry: Equatable, Sendable, Codable {
        let action: ShortcutAction
        var shortcut: Shortcut
    }

    private var entries: [Entry]

    /// Arrows, the digits 1 to 6 and Escape: the keys aim listens to.
    private static let aimKeys: Set<UInt32> = [123, 124, 125, 126, 18, 19, 20, 21, 23, 22, 53]

    public static let standard = ShortcutBook(entries: [
        Entry(action: .arrange, shortcut: Shortcut(keyCode: 0, modifiers: [.control, .option])),
        Entry(action: .putBack, shortcut: Shortcut(keyCode: 0, modifiers: [.control, .option, .shift])),
        Entry(action: .draw, shortcut: Shortcut(keyCode: 2, modifiers: [.control, .option])),
    ])

    /// The actions that have a shortcut, in the order they were first given one.
    public var actions: [ShortcutAction] { entries.map(\.action) }

    public subscript(action: ShortcutAction) -> Shortcut? {
        entries.first { $0.action == action }?.shortcut
    }

    /// Why `action` cannot have `shortcut`, nil when it can.
    public func checking(_ shortcut: Shortcut, for action: ShortcutAction) -> ShortcutRefusal? {
        let held = shortcut.modifiers
        if !held.contains(.control), !held.isSuperset(of: [.command, .option]) { return .needsModifier }
        if let other = entries.first(where: { $0.action != action && $0.shortcut == shortcut }) {
            return .usedBy(other.action)
        }
        if action == .arrange {
            // Moving arrange moves aim's keys with it, onto whatever is there.
            if let covered = entries.first(where: { $0.action != action && Self.aims($0.shortcut, shortcut) }) {
                return .usedBy(covered.action)
            }
        } else if let arrange = self[.arrange], Self.aims(shortcut, arrange) {
            return .reserved
        }
        return nil
    }

    /// Nil clears. Nothing changes when refused.
    public mutating func set(_ shortcut: Shortcut?, for action: ShortcutAction) -> ShortcutRefusal? {
        guard let shortcut else {
            if action == .arrange { return .required }
            entries.removeAll { $0.action == action }
            return nil
        }
        if let refusal = checking(shortcut, for: action) { return refusal }
        if let index = entries.firstIndex(where: { $0.action == action }) {
            entries[index].shortcut = shortcut
        } else {
            entries.append(Entry(action: action, shortcut: shortcut))
        }
        return nil
    }

    /// The same shortcuts, each given as the person would give it, so that one from a file breaks no rule.
    public func checked() -> ShortcutBook {
        var book = ShortcutBook.standard
        _ = book.set(nil, for: .putBack)
        _ = book.set(nil, for: .draw)
        if let arrange = self[.arrange] { _ = book.set(arrange, for: .arrange) }
        for entry in entries where entry.action != .arrange { _ = book.set(entry.shortcut, for: entry.action) }
        return book
    }

    /// Drops the shortcuts of shapes and layouts that are gone.
    public mutating func forget(missing keeps: (ShortcutAction) -> Bool) {
        entries.removeAll { !keeps($0.action) }
    }

    private static func aims(_ shortcut: Shortcut, _ arrange: Shortcut) -> Bool {
        shortcut.modifiers == arrange.modifiers && aimKeys.contains(shortcut.keyCode)
    }
}

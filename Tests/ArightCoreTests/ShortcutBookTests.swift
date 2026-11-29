import Foundation
import Testing

@testable import ArightCore

private let keyA: UInt32 = 0
private let keyD: UInt32 = 2
private let keyJ: UInt32 = 38
private let left: UInt32 = 123
private let one: UInt32 = 18
private let escape: UInt32 = 53

private func combo(_ key: UInt32, _ modifiers: Modifiers = [.control, .option]) -> Shortcut {
    Shortcut(keyCode: key, modifiers: modifiers)
}

@Test func theStandardBook() {
    let book = ShortcutBook.standard
    #expect(book[.arrange] == combo(keyA))
    #expect(book[.putBack] == combo(keyA, [.control, .option, .shift]))
    #expect(book[.draw] == combo(keyD))
    #expect(book[.shape(UUID())] == nil)
}

@Test func keysAreShownModifiersFirst() {
    #expect(combo(keyA).display == ["⌃", "⌥", "A"])
    #expect(combo(left, [.command, .shift, .control]).display == ["⌃", "⇧", "⌘", "←"])
    #expect(combo(one, [.option]).display == ["⌥", "1"])
    #expect(combo(200, [.option]).display == ["⌥", "Key 200"])
}

@Test func aShortcutNeedsMoreThanShift() {
    var book = ShortcutBook.standard
    #expect(book.set(combo(keyJ, []), for: .draw) == .needsModifier)
    #expect(book.set(combo(keyJ, [.shift]), for: .draw) == .needsModifier)
    // Option types characters, and Command alone belongs to the app in front.
    #expect(book.set(combo(keyJ, [.option]), for: .draw) == .needsModifier)
    #expect(book.set(combo(keyJ, [.option, .shift]), for: .draw) == .needsModifier)
    #expect(book.set(combo(keyJ, [.command]), for: .draw) == .needsModifier)
    #expect(book.set(combo(keyJ, [.command, .shift]), for: .draw) == .needsModifier)
    #expect(book[.draw] == combo(keyD))
    #expect(book.set(combo(keyJ, [.command, .option]), for: .draw) == nil)
    #expect(book.set(combo(keyJ, [.control]), for: .draw) == nil)
    #expect(book[.draw] == combo(keyJ, [.control]))
}

@Test func twoActionsCannotShareOne() {
    var book = ShortcutBook.standard
    #expect(book.set(combo(keyA), for: .draw) == .usedBy(.arrange))
    // Keeping its own is no conflict.
    #expect(book.set(combo(keyD), for: .draw) == nil)
}

@Test func aimKeysAreReserved() {
    var book = ShortcutBook.standard
    let shape = ShortcutAction.shape(UUID())
    #expect(book.set(combo(left), for: shape) == .reserved)
    #expect(book.set(combo(one), for: shape) == .reserved)
    #expect(book.set(combo(escape), for: shape) == .reserved)
    // The same keys with other modifiers are free.
    #expect(book.set(combo(one, [.control, .command]), for: shape) == nil)
}

@Test func movingTheArrangeShortcutCannotSwallowAnother() {
    var book = ShortcutBook.standard
    let shape = ShortcutAction.shape(UUID())
    #expect(book.set(combo(one, [.control, .command]), for: shape) == nil)
    #expect(book.set(combo(keyJ, [.control, .command]), for: .arrange) == .usedBy(shape))
    #expect(book[.arrange] == combo(keyA))
}

@Test func arrangeCannotBeCleared() {
    var book = ShortcutBook.standard
    #expect(book.set(nil, for: .arrange) == .required)
    #expect(book.set(nil, for: .draw) == nil)
    #expect(book[.draw] == nil)
}

@Test func goneShapesLoseTheirKeys() {
    var book = ShortcutBook.standard
    let kept = UUID()
    _ = book.set(combo(keyJ), for: .shape(kept))
    _ = book.set(combo(keyJ, [.control]), for: .layout(UUID()))
    book.forget { action in
        if case .shape(let id) = action { return id == kept }
        if case .layout = action { return false }
        return true
    }
    #expect(book.actions == [.arrange, .putBack, .draw, .shape(kept)])
}

@Test func theBookIsRememberedAndStartsStandard() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.shortcuts == .standard)
    var book = store.shortcuts
    _ = book.set(combo(keyJ), for: .draw)
    store.shortcuts = book
    #expect(suite.store().shortcuts[.draw] == combo(keyJ))
}

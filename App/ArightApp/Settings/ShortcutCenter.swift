import ArightCore
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Registers the shortcuts in the book with the system, and says what each press should do.
@MainActor
final class ShortcutCenter: ShortcutRegistrar {
    /// What a press of an action's shortcut does. Arrange is handled by aim, which also watches the release.
    var perform: (ShortcutAction) -> Void = { _ in }

    private let hotKeys: HotKeys
    private let aim: () -> AimController
    private var bound: [ShortcutAction: Shortcut] = [:]
    private var ids: [ShortcutAction: UInt32] = [.putBack: 2, .draw: 3]
    /// Ids from here on are given to shapes and layouts as they ask.
    private var nextID: UInt32 = 100
    private var suspended = false

    init(hotKeys: HotKeys, aim: @escaping () -> AimController) {
        self.hotKeys = hotKeys
        self.aim = aim
    }

    func bind(_ shortcut: Shortcut, to action: ShortcutAction) -> Bool {
        unbind(action)
        // While keys are being typed they are all given up; this one is taken with the rest afterwards.
        guard suspended || register(shortcut, action) else { return false }
        bound[action] = shortcut
        return true
    }

    func unbind(_ action: ShortcutAction) {
        guard bound.removeValue(forKey: action) != nil, !suspended else { return }
        release(action)
    }

    func suspend() {
        guard !suspended else { return }
        for action in bound.keys { release(action) }
        suspended = true
    }

    func resume() -> [ShortcutAction] {
        guard suspended else { return [] }
        suspended = false
        return bound.filter { !register($0.value, $0.key) }.map(\.key)
    }

    private func register(_ shortcut: Shortcut, _ action: ShortcutAction) -> Bool {
        if action == .arrange { return aim().bind(shortcut) }
        let id = ids[action] ?? nextID
        if ids[action] == nil {
            ids[action] = id
            nextID += 1
        }
        return hotKeys.register(id: id, keyCode: shortcut.keyCode, modifiers: shortcut.modifiers.carbon) {
            [weak self] in
            self?.perform(action)
        }
    }

    private func release(_ action: ShortcutAction) {
        if action == .arrange {
            aim().unbind()
        } else if let id = ids[action] {
            hotKeys.unregister(id: id)
        }
    }
}

extension Modifiers {
    var carbon: UInt32 {
        let pairs: [(Modifiers, Int)] = [
            (.control, controlKey), (.option, optionKey), (.shift, shiftKey),
            (.command, cmdKey),
        ]
        return pairs.filter { contains($0.0) }.reduce(0) { $0 | UInt32($1.1) }
    }

    var eventFlags: CGEventFlags {
        let pairs: [(Modifiers, CGEventFlags)] = [
            (.control, .maskControl), (.option, .maskAlternate), (.shift, .maskShift), (.command, .maskCommand),
        ]
        return pairs.filter { contains($0.0) }.reduce(into: CGEventFlags()) { $0.insert($1.1) }
    }
}

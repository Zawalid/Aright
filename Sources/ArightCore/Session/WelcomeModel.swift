import Observation

public enum WelcomeStep: Equatable, Sendable {
    case permission, firstPress, done
}

/// The first run: the permission, then a first press.
@MainActor
@Observable
public final class WelcomeModel {
    public private(set) var step = WelcomeStep.permission
    /// Whether there is still a welcome to give.
    public private(set) var isNeeded: Bool

    private let store: any ChoiceStore
    private let system: any WindowSystem

    public init(store: any ChoiceStore, system: any WindowSystem) {
        self.store = store
        self.system = system
        isNeeded = !store.isWelcomed
        look()
    }

    /// Notices the permission being given or taken away.
    public func look() {
        guard step != .done else { return }
        step = system.isTrusted ? .firstPress : .permission
    }

    public func pressed(_ outcome: Outcome) {
        guard isNeeded, case .arranged = outcome else { return }
        step = .done
        end()
    }

    public func skip() {
        end()
    }

    /// Asked for again.
    public func again() {
        store.isWelcomed = false
        isNeeded = true
        step = .permission
        look()
    }

    private func end() {
        isNeeded = false
        store.isWelcomed = true
    }
}

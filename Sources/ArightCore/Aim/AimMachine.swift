/// Something that happened to the arrange shortcut or, while aiming, to its keys.
public enum AimEvent: Equatable, Sendable {
    case keyDown, keyUp, modifiersUp
    /// The shortcut has been down for the hold time.
    case held
    case previous, next
    case lead(Int)
    case escape, confirm
    /// The keys can no longer be trusted: the screen slept or the session changed.
    case lost
}

public enum AimAction: Equatable, Sendable {
    case startTimer, arrange, open
    case step(Int)
    case lead(Int)
    case apply, close
}

/// Decides between a tap and a hold, and what the keys do while aiming. A tap arranges; a hold aims, and letting go of
/// Control or Option applies what is aimed at.
public struct AimMachine: Sendable {
    private enum State {
        case resting, pressed, aiming
    }

    /// Set before a press: with VoiceOver on, letting go does not apply, Return does.
    public var confirmsWithReturn: Bool
    private var state = State.resting

    /// With VoiceOver on, letting go does not apply: Return does.
    public init(confirmsWithReturn: Bool) {
        self.confirmsWithReturn = confirmsWithReturn
    }

    public var isAiming: Bool { state == .aiming }
    /// Down, and not yet known to be a tap or a hold.
    public var isPressed: Bool { state == .pressed }

    /// Aim could not open.
    public mutating func failed() {
        state = .resting
    }

    public mutating func handle(_ event: AimEvent) -> [AimAction] {
        switch (state, event) {
        case (.resting, .keyDown):
            state = .pressed
            return [.startTimer]
        case (.pressed, .keyUp), (.pressed, .modifiersUp):
            state = .resting
            return [.arrange]
        case (.pressed, .held):
            state = .aiming
            return [.open]
        case (.pressed, .lost):
            state = .resting
            return []
        case (.aiming, .keyDown), (.aiming, .next):
            return [.step(1)]
        case (.aiming, .previous):
            return [.step(-1)]
        case (.aiming, .lead(let number)):
            return [.lead(number)]
        case (.aiming, .modifiersUp) where !confirmsWithReturn,
            (.aiming, .confirm) where confirmsWithReturn:
            state = .resting
            return [.apply, .close]
        case (.aiming, .escape), (.aiming, .lost):
            state = .resting
            return [.close]
        default:
            return []
        }
    }
}

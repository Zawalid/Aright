import Testing

@testable import ArightCore

private func run(_ events: [AimEvent], voiceOver: Bool = false) -> [[AimAction]] {
    var machine = AimMachine(confirmsWithReturn: voiceOver)
    return events.map { machine.handle($0) }
}

@Test func aTapArrangesOnce() {
    #expect(run([.keyDown, .keyUp, .modifiersUp]) == [[.startTimer], [.arrange], []])
}

@Test func lettingGoOfAModifierFirstIsStillATap() {
    #expect(run([.keyDown, .modifiersUp, .keyUp]) == [[.startTimer], [.arrange], []])
}

@Test func holdingOpensAim() {
    #expect(run([.keyDown, .held, .keyUp, .modifiersUp]) == [[.startTimer], [.open], [], [.apply, .close]])
}

@Test func aLateTimerAfterATapDoesNothing() {
    #expect(run([.keyDown, .keyUp, .held]) == [[.startTimer], [.arrange], []])
}

@Test func arrowsAndNumbersWorkOnlyWhileAiming() {
    #expect(run([.next, .keyDown, .next, .lead(2), .escape]) == [[], [.startTimer], [], [], []])
    #expect(
        run([.keyDown, .held, .next, .previous, .lead(2)])
            == [[.startTimer], [.open], [.step(1)], [.step(-1)], [.lead(2)]])
}

@Test func pressingAgainWhileAimingStepsForward() {
    #expect(run([.keyDown, .held, .keyUp, .keyDown]) == [[.startTimer], [.open], [], [.step(1)]])
}

@Test func escapeClosesAndTheReleaseThenDoesNothing() {
    #expect(run([.keyDown, .held, .escape, .keyUp, .modifiersUp]) == [[.startTimer], [.open], [.close], [], []])
}

@Test func lostKeysCloseWithoutApplying() {
    #expect(run([.keyDown, .held, .lost, .modifiersUp]) == [[.startTimer], [.open], [.close], []])
    // Lost before it opened: nothing to close, and no late opening.
    #expect(run([.keyDown, .lost, .held, .keyUp]) == [[.startTimer], [], [], []])
}

@Test func aSecondPressBeforeTheTimerIsNotCounted() {
    #expect(run([.keyDown, .keyDown, .keyUp]) == [[.startTimer], [], [.arrange]])
}

@Test func withVoiceOverOnlyReturnApplies() {
    #expect(
        run([.keyDown, .held, .keyUp, .modifiersUp, .next, .confirm], voiceOver: true)
            == [[.startTimer], [.open], [], [], [.step(1)], [.apply, .close]])
}

@Test func returnDoesNothingWithoutVoiceOver() {
    #expect(run([.keyDown, .held, .confirm]) == [[.startTimer], [.open], []])
}

@Test func repeatedTapsEachArrange() {
    #expect(
        run([.keyDown, .keyUp, .keyDown, .keyUp]) == [[.startTimer], [.arrange], [.startTimer], [.arrange]])
}

@Test func aimThatCouldNotOpenGoesBackToRest() {
    var machine = AimMachine(confirmsWithReturn: false)
    _ = machine.handle(.keyDown)
    _ = machine.handle(.held)
    #expect(machine.isAiming)
    machine.failed()
    #expect(!machine.isAiming)
    #expect(machine.handle(.modifiersUp) == [])
    #expect(machine.handle(.keyDown) == [.startTimer])
}

@Test func itSaysWhetherTheShortcutIsStillBeingTimed() {
    var machine = AimMachine(confirmsWithReturn: false)
    #expect(!machine.isPressed)
    _ = machine.handle(.keyDown)
    #expect(machine.isPressed)
    _ = machine.handle(.held)
    #expect(!machine.isPressed && machine.isAiming)
}

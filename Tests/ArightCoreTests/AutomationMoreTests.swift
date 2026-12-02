import Foundation
import Testing

@testable import ArightCore

private func made(_ trigger: Trigger, on: Bool = true, steps: [AutomationStep] = [.hideOthers(kept: [])])
    -> Automation
{
    Automation(id: UUID(), name: "a", isOn: on, trigger: trigger, steps: steps, putsBack: false)
}

@Test func aScreenThatGoesStartsWhatWaitsForThat() {
    let one = made(.displayGone("Studio"))
    var triggers = Triggers(displays: ["Built-in"])
    let came = triggers.firing(for: .displays(["Built-in", "Studio"]), in: [one], now: Date())
    #expect(came == Firing(starts: [], ends: []))
    let went = triggers.firing(for: .displays(["Built-in"]), in: [one], now: Date())
    #expect(went == Firing(starts: [one.id], ends: []))
}

@Test func aShortcutStartsItsOwnAutomationAsOftenAsItIsPressed() {
    let one = made(.shortcut)
    let other = made(.shortcut)
    let off = made(.shortcut, on: false)
    var triggers = Triggers(displays: [])
    let now = Date()
    for _ in 0..<2 {
        let firing = triggers.firing(for: .shortcut(one.id), in: [one, other, off], now: now)
        #expect(firing == Firing(starts: [one.id], ends: []))
    }
    #expect(triggers.firing(for: .shortcut(off.id), in: [off], now: now).starts == [])
}

@Test func theNewTriggersSayWhatTheyWaitFor() {
    let now = Date()
    #expect(
        made(.displayGone("Studio")).status(screens: ["Studio"], now: now) == .screenGone("Studio", connected: true))
    #expect(made(.shortcut).status(screens: [], now: now) == .shortcut)
    #expect(!Trigger.shortcut.canEnd && !Trigger.displayGone("Studio").canEnd)
}

@Test func aWaitMustBeOfALengthThatEnds() {
    #expect(made(.wake, steps: [.wait(seconds: 5)]).isValid)
    #expect(!made(.wake, steps: [.wait(seconds: 0)]).isValid)
    #expect(!made(.wake, steps: [.wait(seconds: 100_000)]).isValid)
}

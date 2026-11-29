import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let noon = Date(timeIntervalSince1970: 1_000_000)

private func starts(_ firing: Firing) -> [UUID] { firing.starts }

@Test func aScreenThatAppearsStartsAndOneThatGoesEnds() {
    let desk = automation(trigger: .display("Studio"))
    var triggers = Triggers(displays: ["Built-in"])
    let plugged = triggers.firing(for: .displays(["Built-in", "Studio"]), in: [desk], now: noon)
    #expect(plugged == Firing(starts: [desk.id], ends: []))
    let unplugged = triggers.firing(for: .displays(["Built-in"]), in: [desk], now: noon + 60)
    #expect(unplugged == Firing(starts: [], ends: [desk.id]))
}

@Test func aScreenAlreadyThereDoesNotStart() {
    let desk = automation(trigger: .display("Studio"))
    var triggers = Triggers(displays: ["Studio"])
    #expect(triggers.firing(for: .displays(["Studio"]), in: [desk], now: noon) == Firing(starts: [], ends: []))
}

@Test func aSecondScreenOfTheSameNameDoesNotStartAgain() {
    let desk = automation(trigger: .display("Studio"))
    var triggers = Triggers(displays: ["Studio"])
    #expect(triggers.firing(for: .displays(["Studio", "Studio"]), in: [desk], now: noon).starts == [])
    #expect(triggers.firing(for: .displays(["Studio"]), in: [desk], now: noon).ends == [])
}

@Test func appsStartAndEnd() {
    let work = automation(trigger: .appOpens(chrome))
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .appOpened("other"), in: [work], now: noon).starts == [])
    #expect(triggers.firing(for: .appOpened(chrome), in: [work], now: noon).starts == [work.id])
    #expect(triggers.firing(for: .appQuit(chrome), in: [work], now: noon) == Firing(starts: [], ends: [work.id]))
}

@Test func quittingCanBeItsOwnTrigger() {
    let after = automation(trigger: .appQuits(chrome))
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .appQuit(chrome), in: [after], now: noon) == Firing(starts: [after.id], ends: []))
}

@Test func switchedOffNeverStartsButCanStillEnd() {
    let off = automation(on: false, trigger: .appOpens(chrome))
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .appOpened(chrome), in: [off], now: noon).starts == [])
    #expect(triggers.firing(for: .appQuit(chrome), in: [off], now: noon).ends == [off.id])
}

@Test func twoOnOneTriggerKeepListOrder() {
    let (first, second) = (automation("a"), automation("b"))
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .woke, in: [first, second], now: noon).starts == [first.id, second.id])
}

@Test func theSameOneNotTwiceInTenSeconds() {
    let wake = automation()
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .woke, in: [wake], now: noon).starts == [wake.id])
    #expect(triggers.firing(for: .woke, in: [wake], now: noon + 9).starts == [])
    #expect(triggers.firing(for: .woke, in: [wake], now: noon + 10).starts == [wake.id])
}

@Test func aTimeStartsOnlyTheOneWhoseTimeItIs() {
    let time = Trigger.time(DayTime(hour: 9, minute: 0, weekdays: [2]))
    let (first, second) = (automation("a", trigger: time), automation("b", trigger: time))
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .time(second.id), in: [first, second], now: noon).starts == [second.id])
    #expect(triggers.firing(for: .time(UUID()), in: [first, second], now: noon + 60).starts == [])
}

@Test func aScreenPluggedStraightBackInStartsAgain() {
    let desk = automation(trigger: .display("Studio"))
    var triggers = Triggers(displays: [])
    #expect(triggers.firing(for: .displays(["Studio"]), in: [desk], now: noon).starts == [desk.id])
    _ = triggers.firing(for: .displays([]), in: [desk], now: noon + 3)
    #expect(triggers.firing(for: .displays(["Studio"]), in: [desk], now: noon + 6).starts == [desk.id])
}

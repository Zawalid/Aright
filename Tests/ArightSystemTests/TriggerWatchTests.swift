import ArightCore
import Foundation
import Testing

@testable import ArightSystem

private let noon = Date(timeIntervalSince1970: 1_000_000)

private var london: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
    return calendar
}

/// Nine on any day.
private func nine() -> DayTime { DayTime(hour: 9, minute: 0, weekdays: Set(1...7)) }

private func at(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    london.date(
        from: DateComponents(year: 2026, month: 11, day: 30, hour: hour, minute: minute, second: second))
        ?? .distantPast
}

@Test func screensAreTakenInOnceTheyAreQuietForTwoSeconds() {
    var settling = Settling()
    let got1 = settling.isDue(at: noon)
    #expect(!got1)
    settling.change(at: noon)
    settling.change(at: noon + 1)
    let got2 = settling.isDue(at: noon + 2.5)
    #expect(!got2)
    let got3 = settling.isDue(at: noon + 3)
    #expect(got3)
    let got4 = settling.isDue(at: noon + 4)
    #expect(!got4)
}

@Test func wakingToAnOpenScreenCountsAtOnce() {
    var gate = WakeGate()
    let got5 = gate.woke(at: noon)
    #expect(got5)
}

@Test func wakingToALockedScreenWaitsForTheUnlock() {
    var gate = WakeGate()
    gate.lock()
    let got6 = gate.woke(at: noon)
    #expect(!got6)
    let got7 = gate.unlock(at: noon + 120)
    #expect(got7)
    let got8 = gate.unlock(at: noon + 121)
    #expect(!got8)
}

@Test func anUnlockLongAfterWakingDoesNotCount() {
    var gate = WakeGate()
    gate.lock()
    _ = gate.woke(at: noon)
    let got9 = gate.unlock(at: noon + 601)
    #expect(!got9)
}

@Test func anUnlockWithoutAWakeDoesNothing() {
    var gate = WakeGate()
    gate.lock()
    let got10 = gate.unlock(at: noon)
    #expect(!got10)
}

@Test func aTimeComesOnce() {
    let id = UUID()
    var alarm = Alarm()
    alarm.set([(id, nine())], now: at(8, 0))
    let got11 = alarm.next(calendar: london, now: at(8, 0))
    #expect(got11 == at(9, 0))
    let got12 = alarm.due(calendar: london, now: at(9, 0, 1), locked: false)
    #expect(got12 == [id])
    let got13 = alarm.due(calendar: london, now: at(9, 0, 30), locked: false)
    #expect(got13 == [])
    let got14 = alarm.next(calendar: london, now: at(9, 0, 30))
    #expect(got14 ?? noon > at(9, 0, 30))
}

@Test func aTimeSleptThroughIsSkipped() {
    let id = UUID()
    var alarm = Alarm()
    alarm.set([(id, nine())], now: at(8, 0))
    let got15 = alarm.due(calendar: london, now: at(9, 5), locked: false)
    #expect(got15 == [])
    let got16 = alarm.next(calendar: london, now: at(9, 5))
    #expect(got16 ?? noon > at(9, 5))
}

@Test func aTimeWhileLockedIsSkipped() {
    let id = UUID()
    var alarm = Alarm()
    alarm.set([(id, nine())], now: at(8, 0))
    let got17 = alarm.due(calendar: london, now: at(9, 0, 1), locked: true)
    #expect(got17 == [])
    let got18 = alarm.due(calendar: london, now: at(9, 0, 20), locked: false)
    #expect(got18 == [])
}

@Test func switchingOnJustAfterTheTimeDoesNotStartIt() {
    let id = UUID()
    var alarm = Alarm()
    alarm.set([(id, nine())], now: at(9, 0, 20))
    let got19 = alarm.due(calendar: london, now: at(9, 0, 21), locked: false)
    #expect(got19 == [])
}

@Test func listingAgainKeepsWhatIsAboutToCome() {
    let id = UUID()
    var alarm = Alarm()
    alarm.set([(id, nine())], now: at(8, 0))
    alarm.set([(id, nine())], now: at(9, 0, 5))
    let got20 = alarm.due(calendar: london, now: at(9, 0, 6), locked: false)
    #expect(got20 == [id])
}

@Test func aChangedTimeStartsAfresh() {
    let id = UUID()
    var alarm = Alarm()
    alarm.set([(id, nine())], now: at(8, 0))
    alarm.set([(id, DayTime(hour: 10, minute: 0, weekdays: Set(1...7)))], now: at(10, 0, 20))
    let got21 = alarm.due(calendar: london, now: at(10, 0, 21), locked: false)
    #expect(got21 == [])
}

@Test func screensAreNotReadAsleepLockedOrJustAfterWaking() {
    var gate = WakeGate()
    let ready1 = gate.screensReady(after: noon)
    #expect(ready1 == noon)
    gate.sleep()
    let ready2 = gate.screensReady(after: noon)
    #expect(ready2 == nil)
    gate.lock()
    _ = gate.woke(at: noon + 100)
    let ready3 = gate.screensReady(after: noon + 100)
    #expect(ready3 == nil)
    _ = gate.unlock(at: noon + 200)
    let ready4 = gate.screensReady(after: noon + 201)
    #expect(ready4 == noon + 210)
    let ready5 = gate.screensReady(after: noon + 300)
    #expect(ready5 == noon + 300)
}

@Test func screensWaitAfterWakingWithoutALock() {
    var gate = WakeGate()
    gate.sleep()
    _ = gate.woke(at: noon)
    let ready6 = gate.screensReady(after: noon + 2)
    #expect(ready6 == noon + 10)
}

import Foundation
import Testing

@testable import ArightCore

private func calendar(_ zone: String = "America/New_York") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    return calendar
}

private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar().date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))
        ?? .distantPast
}

private let everyDay: Set<Int> = Set(1...7)

@Test func theNextTimeIsOnAChosenWeekday() {
    // 2026-11-29 is a Sunday.
    let weekdays = DayTime(hour: 9, minute: 30, weekdays: [2, 6])
    #expect(Schedule.next(weekdays, after: date(11, 29, 12), calendar: calendar()) == date(11, 30, 9, 30))
    #expect(Schedule.next(weekdays, after: date(11, 30, 9, 30), calendar: calendar()) == date(12, 4, 9, 30))
    #expect(Schedule.next(weekdays, after: date(11, 30, 9, 29), calendar: calendar()) == date(11, 30, 9, 30))
}

@Test func noDayNoTime() {
    let never = DayTime(hour: 9, minute: 0, weekdays: [])
    #expect(Schedule.next(never, after: date(11, 29, 12), calendar: calendar()) == nil)
}

/// On 8 March 2026 the clocks in New York jump from two to three.
@Test func aTimeSkippedByAClockChangeStillHappensOnce() throws {
    let time = DayTime(hour: 2, minute: 30, weekdays: everyDay)
    let first = try #require(Schedule.next(time, after: date(3, 8, 0), calendar: calendar()))
    #expect(first == date(3, 8, 3))
    #expect(Schedule.next(time, after: first, calendar: calendar()) == date(3, 9, 2, 30))
}

/// On 1 November 2026 the hour from one to two happens twice.
@Test func aRepeatedHourHappensOnce() throws {
    let time = DayTime(hour: 1, minute: 30, weekdays: everyDay)
    let first = try #require(Schedule.next(time, after: date(11, 1, 0), calendar: calendar()))
    #expect(Schedule.next(time, after: first, calendar: calendar()) == date(11, 2, 1, 30))
    // Asked again between the two half past ones, it still does not happen a second time.
    #expect(Schedule.next(time, after: first.addingTimeInterval(1800), calendar: calendar()) == date(11, 2, 1, 30))
}

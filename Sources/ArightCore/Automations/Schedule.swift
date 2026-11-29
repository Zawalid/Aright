import Foundation

/// When a time of day next comes round.
public enum Schedule {
    /// A time noticed later than this was missed, as when the Mac slept through it.
    public static let grace: TimeInterval = 60

    /// A time the clocks jump over happens just after the jump; one they repeat happens the first time only.
    public static func next(_ time: DayTime, after date: Date, calendar: Calendar) -> Date? {
        time.weekdays.compactMap { weekday in
            let wanted = DateComponents(hour: time.hour, minute: time.minute, weekday: weekday)
            var from = date
            // Asked between two showings of the same time, the calendar may offer the second one.
            while let found = calendar.nextDate(
                after: from, matching: wanted, matchingPolicy: .nextTime, repeatedTimePolicy: .first)
            {
                let day = calendar.startOfDay(for: found).addingTimeInterval(-1)
                let first = calendar.nextDate(
                    after: day, matching: wanted, matchingPolicy: .nextTime, repeatedTimePolicy: .first)
                guard let first, calendar.isDate(first, inSameDayAs: found), first <= date else { return found }
                from = found
            }
            return nil
        }.min()
    }
}

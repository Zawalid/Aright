import Foundation
import Testing

@testable import ArightCore

private func place() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("aright-runs-\(UUID().uuidString).json")
}

private func record(_ seconds: TimeInterval, _ result: RunResult = .ran) -> RunRecord {
    RunRecord(date: Date(timeIntervalSince1970: seconds), result: result)
}

@Test func aRunIsRemembered() {
    let history = RunHistory(file: place())
    let id = UUID()
    history.add(record(10), for: id)
    history.add(record(20, .skipped(2)), for: id)
    #expect(history.records(for: id) == [record(20, .skipped(2)), record(10)])
    #expect(history.records(for: UUID()) == [])
}

@Test func onlyTheLastFiveStay() {
    let history = RunHistory(file: place())
    let (one, other) = (UUID(), UUID())
    history.add(record(0), for: other)
    for second in 1...7 { history.add(record(TimeInterval(second)), for: one) }
    #expect(history.records(for: one).map(\.date.timeIntervalSince1970) == [7, 6, 5, 4, 3])
    #expect(history.records(for: other) == [record(0)])
}

@Test func historySurvivesAReload() {
    let file = place()
    let id = UUID()
    RunHistory(file: file).add(record(5, .putBack), for: id)
    #expect(RunHistory(file: file).records(for: id) == [record(5, .putBack)])
}

@Test func aDamagedHistoryIsKeptAsideAndRunsGoOn() throws {
    let file = place()
    try Data("not a history".utf8).write(to: file)
    let history = RunHistory(file: file, now: { Date(timeIntervalSince1970: 99) })
    #expect(FileManager.default.fileExists(atPath: file.appendingPathExtension("unreadable-99").path))
    let id = UUID()
    history.add(record(1), for: id)
    #expect(RunHistory(file: file).records(for: id) == [record(1)])
}

@Test func aNewerHistoryIsLeftAsItIs() throws {
    let file = place()
    let newer = Data(#"{"version":2,"runs":[]}"#.utf8)
    try newer.write(to: file)
    let history = RunHistory(file: file)
    let id = UUID()
    history.add(record(1), for: id)
    #expect(history.records(for: id) == [record(1)])
    #expect(try Data(contentsOf: file) == newer)
}

@Test func historyOfWhatIsGoneIsDroppedAtLaunch() {
    let file = place()
    let (kept, gone) = (UUID(), UUID())
    let first = RunHistory(file: file)
    first.add(record(1), for: kept)
    first.add(record(2), for: gone)
    first.keepOnly([kept])
    let second = RunHistory(file: file)
    #expect(second.records(for: kept) == [record(1)])
    #expect(second.records(for: gone) == [])
}

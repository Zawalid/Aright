import Foundation
import Testing

@testable import ArightCore

func automation(
    _ name: String = "Desk", on: Bool = true, trigger: Trigger = .wake, steps: [AutomationStep] = [],
    putsBack: Bool = false
) -> Automation {
    Automation(id: UUID(), name: name, isOn: on, trigger: trigger, steps: steps, putsBack: putsBack)
}

private final class Folder {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("aright-auto-\(UUID().uuidString)")
    var file: URL { url.appendingPathComponent("automations.json") }

    func library() -> AutomationLibrary { AutomationLibrary(file: file) }

    deinit { try? FileManager.default.removeItem(at: url) }
}

@Test func savedAutomationsComeBackInOrder() throws {
    let folder = Folder()
    let site = try #require(URL(string: "veil://on"))
    let first = automation(
        trigger: .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3])),
        steps: [
            .layout(UUID()), .shape(UUID()), .open(.folder("/tmp")), .hideOthers(kept: ["a"]), .link(site),
            .sound(uid: "u", name: "Speakers"),
        ])
    var second = automation("Calls", trigger: .appOpens("us.zoom.xos"), putsBack: true)
    let library = folder.library()
    #expect(library.save(first) && library.save(second))
    second.name = "Meetings"
    #expect(library.save(second))
    #expect(folder.library().automations == [first, second])
    #expect(library.delete(first.id))
    #expect(folder.library().automations == [second])
    #expect(library.insert(first, at: 0))
    #expect(folder.library().automations == [first, second])
}

@Test func movingChangesTheOrder() {
    let folder = Folder()
    let (a, b, c) = (automation("a"), automation("b"), automation("c"))
    let library = folder.library()
    #expect(library.save(a) && library.save(b) && library.save(c))
    #expect(library.move(c.id, to: 0))
    #expect(library.automations.map(\.name) == ["c", "a", "b"])
    #expect(library.move(c.id, to: 99))
    #expect(library.automations.map(\.name) == ["a", "b", "c"])
}

@Test func aDamagedAutomationFileIsKeptAside() throws {
    let folder = Folder()
    try FileManager.default.createDirectory(at: folder.url, withIntermediateDirectories: true)
    try Data("nonsense".utf8).write(to: folder.file)
    guard case .unreadable(let kept) = folder.library().problem else {
        Issue.record("no problem reported")
        return
    }
    #expect(try String(contentsOf: kept, encoding: .utf8) == "nonsense")
}

@Test(arguments: [
    DayTime(hour: 24, minute: 0, weekdays: [1]), DayTime(hour: 9, minute: 60, weekdays: [1]),
    DayTime(hour: -1, minute: 0, weekdays: [1]), DayTime(hour: 9, minute: 0, weekdays: []),
    DayTime(hour: 9, minute: 0, weekdays: [0]), DayTime(hour: 9, minute: 0, weekdays: [8]),
])
func aTimeOutsideTheDayOrWithoutDaysIsNotSaved(_ time: DayTime) {
    let folder = Folder()
    #expect(!folder.library().save(automation(trigger: .time(time))))
}

@Test func onlyDisplaysAndOpenedAppsCanEnd() {
    #expect(Trigger.display("Studio").canEnd && Trigger.appOpens("a").canEnd)
    #expect(!Trigger.appQuits("a").canEnd && !Trigger.wake.canEnd)
    #expect(!Trigger.time(DayTime(hour: 9, minute: 0, weekdays: [1])).canEnd)
}

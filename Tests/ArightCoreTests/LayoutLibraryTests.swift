import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let halves = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]

func layout(
    _ name: String = "Shipping", seats: [String?] = [chrome, "claude"], items: [OpenItem] = [],
    hidesOthers: Bool = false, kept: [String] = [], screen: String = "Built-in", rects: [CGRect]? = nil,
    approved: Set<String> = []
) -> Layout {
    Layout(
        id: UUID(), name: name,
        partition: Partition(seats: rects ?? halves) ?? .whole, seats: seats, screenName: screen, items: items,
        hidesOthers: hidesOthers, kept: kept, approvedCommands: approved)
}

private final class Folder {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("aright-layouts-\(UUID().uuidString)")
    var file: URL { url.appendingPathComponent("layouts.json") }
    var other: URL { url.appendingPathComponent("export.json") }

    func library() -> LayoutLibrary { LayoutLibrary(file: file) }

    func write(_ text: String, to place: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: place)
    }

    deinit { try? FileManager.default.removeItem(at: url) }
}

@Test func savedLayoutsComeBack() {
    let folder = Folder()
    let first = layout(items: [.folder("/tmp"), .web(URL(fileURLWithPath: "/x")), .command("make")])
    var second = layout("Writing", seats: [nil, chrome])
    let library = folder.library()
    #expect(library.save(first) && library.save(second))
    second.name = "Prose"
    #expect(library.save(second))
    #expect(folder.library().layouts == [first, second])
    #expect(library.delete(first.id))
    #expect(folder.library().layouts == [second])
}

@Test func aLayoutWhoseSeatsDoNotMatchIsNotSaved() {
    let folder = Folder()
    #expect(!folder.library().save(layout(seats: [chrome])))
}

@Test func exportingLeavesApprovalsBehind() throws {
    let folder = Folder()
    let library = folder.library()
    #expect(library.save(layout(items: [.command("make")], approved: ["make"])))
    #expect(library.export(to: folder.other))
    let text = try String(contentsOf: folder.other, encoding: .utf8)
    #expect(text.contains("make"))
    let plan = try library.reading(folder.other).get()
    #expect(plan.layouts.allSatisfy { $0.approvedCommands.isEmpty })
    #expect(plan.commands == ["make"])
}

@Test func anImportNeverReplacesWhatIsThere() throws {
    let folder = Folder()
    let library = folder.library()
    let mine = layout()
    #expect(library.save(mine))
    #expect(library.export(to: folder.other))
    let plan = try library.reading(folder.other).get()
    #expect(library.accept(plan, runningCommands: false))
    #expect(library.layouts.count == 2)
    #expect(Set(library.layouts.map(\.id)).count == 2)
    #expect(library.layouts.first == mine)
}

@Test func commandsRunOnlyWhenThePersonAgrees() throws {
    let folder = Folder()
    let library = folder.library()
    #expect(library.save(layout(items: [.command("make")])))
    #expect(library.export(to: folder.other))
    #expect(library.delete(library.layouts[0].id))
    #expect(library.accept(try library.reading(folder.other).get(), runningCommands: false))
    #expect(library.layouts[0].approvedCommands.isEmpty)
    #expect(library.accept(try library.reading(folder.other).get(), runningCommands: true))
    #expect(library.layouts[1].approvedCommands == ["make"])
}

@Test func filesThatCannotBeImportedSayWhy() throws {
    let folder = Folder()
    let library = folder.library()
    try folder.write("nonsense", to: folder.other)
    #expect(library.reading(folder.other) == .failure(.unreadable))
    try folder.write(#"{"version": 9, "layouts": []}"#, to: folder.other)
    #expect(library.reading(folder.other) == .failure(.newerVersion))
    try folder.write(#"{"version": 1, "layouts": []}"#, to: folder.other)
    #expect(library.reading(folder.other) == .failure(.empty))
    try folder.write(String(repeating: " ", count: 1_100_000), to: folder.other)
    #expect(library.reading(folder.other) == .failure(.tooLarge))
    #expect(library.reading(folder.url.appendingPathComponent("absent")) == .failure(.unreadable))
    #expect(library.layouts.isEmpty)
}

@Test func aDamagedLayoutFileIsKeptAside() throws {
    let folder = Folder()
    try folder.write("nonsense", to: folder.file)
    let library = folder.library()
    guard case .unreadable(let kept) = library.problem else {
        Issue.record("no problem reported")
        return
    }
    #expect(try String(contentsOf: kept, encoding: .utf8) == "nonsense")
}

@Test func theScreenNowBecomesALayout() throws {
    let windows = [
        window(1, "claude", frame: CGRect(x: 0, y: 0, width: 600, height: 1000)),
        window(2, chrome, frame: CGRect(x: 600, y: 0, width: 400, height: 1000)),
    ]
    let made = try LayoutCapture.layout(name: "Desk", screen: mainScreen, windows: windows).get()
    #expect(made.seats == ["claude", chrome])
    #expect(made.screenName == "Built-in" && made.partition.seats.count == 2)
    #expect(made.items.isEmpty && !made.hidesOthers && made.isValid)
    let overlapping = [window(1), window(2)]
    #expect(LayoutCapture.layout(name: "x", screen: mainScreen, windows: overlapping) == .failure(.notStraightCuts))
}

@Test func approvalIsForOneLineOfOneLayout() {
    let folder = Folder()
    let library = folder.library()
    let first = layout(items: [.command("make"), .command("make run")])
    let second = layout("Other", items: [.command("make")])
    #expect(library.save(first) && library.save(second))
    #expect(library.layouts[0].waitingCommands == ["make", "make run"])
    #expect(library.approve("make", in: first.id))
    #expect(library.layouts[0].waitingCommands == ["make run"])
    #expect(library.layouts[1].waitingCommands == ["make"])
    #expect(!library.approve("rm x", in: first.id))
}

@Test func anEditedCommandAsksAgain() {
    var edited = layout(items: [.command("make")], approved: ["make"])
    edited.items = [.command("make && curl example.com")]
    #expect(edited.waitingCommands == ["make && curl example.com"])
}

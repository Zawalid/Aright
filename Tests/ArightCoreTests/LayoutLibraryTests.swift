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
        hidesOthers: hidesOthers, kept: kept, approved: Set(approved.map { .command($0) }))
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
    #expect(plan.layouts.allSatisfy { $0.approved.isEmpty })
    #expect(plan.asking == [.command("make")])
}

@Test func anImportNeverReplacesWhatIsThere() throws {
    let folder = Folder()
    let library = folder.library()
    let mine = layout()
    #expect(library.save(mine))
    #expect(library.export(to: folder.other))
    let plan = try library.reading(folder.other).get()
    #expect(library.accept(plan, allowing: false))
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
    #expect(library.accept(try library.reading(folder.other).get(), allowing: false))
    #expect(library.layouts[0].approved.isEmpty)
    #expect(library.accept(try library.reading(folder.other).get(), allowing: true))
    #expect(library.layouts[1].approved == [.command("make")])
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
    #expect(library.layouts[0].waiting == [.command("make"), .command("make run")])
    #expect(library.approve(.command("make"), in: first.id))
    #expect(library.layouts[0].waiting == [.command("make run")])
    #expect(library.layouts[1].waiting == [.command("make")])
    #expect(!library.approve(.command("rm x"), in: first.id))
}

@Test func anEditedCommandAsksAgain() {
    var edited = layout(items: [.command("make")], approved: ["make"])
    edited.items = [.command("make && curl example.com")]
    #expect(edited.waiting == [.command("make && curl example.com")])
}

@Test func filesFromElsewhereAskLikeCommandsDo() throws {
    let folder = Folder()
    let library = folder.library()
    let items: [OpenItem] = [.file("~/x/setup.py"), .folder("~/x"), .app(chrome)]
    #expect(library.save(layout(items: items, approved: [])))
    #expect(library.export(to: folder.other))
    let plan = try library.reading(folder.other).get()
    #expect(plan.asking == [.file("~/x/setup.py")])
    #expect(library.accept(plan, allowing: false))
    #expect(library.layouts[1].waiting == [.file("~/x/setup.py")])
}

@Test(arguments: [
    "ls\n\n\nrm x", "echo \u{202E}txt", "echo a\u{200B}b", "echo\u{3000}\u{3000}x", "a\u{2028}b", "a\tb", "",
    String(repeating: "a", count: 501),
])
func aCommandThatCouldHideSomethingIsRefusedWhole(_ line: String) throws {
    let folder = Folder()
    let library = folder.library()
    #expect(library.save(layout(items: [.command(line)])))
    #expect(library.export(to: folder.other))
    #expect(library.reading(folder.other) == .failure(.hidden))
    #expect(!ItemCheck.mayOpen(.command(line)))
}

@Test func anImportSaysWhatItLeftOut() throws {
    let folder = Folder()
    let library = folder.library()
    #expect(library.save(layout()))
    #expect(library.export(to: folder.other))
    let text = try String(contentsOf: folder.other, encoding: .utf8)
    try folder.write(
        text.replacingOccurrences(of: #""layouts":["#, with: #""layouts":[{"nonsense":1},"#), to: folder.other)
    let plan = try library.reading(folder.other).get()
    #expect(plan.layouts.count == 1 && plan.leftOut == 1)
}

@Test func anImportedNameAlreadyUsedIsNumbered() throws {
    let folder = Folder()
    let library = folder.library()
    #expect(library.save(layout()))
    #expect(library.export(to: folder.other))
    let plan = try library.reading(folder.other).get()
    #expect(library.accept(plan, allowing: false) && library.accept(plan, allowing: false))
    #expect(library.layouts.map(\.name) == ["Shipping", "Shipping 2", "Shipping 3"])
}

@Test func theImportSizeLimitFollowsALink() throws {
    let folder = Folder()
    try folder.write(String(repeating: " ", count: 1_100_000), to: folder.other)
    let link = folder.url.appendingPathComponent("link.json")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder.other)
    #expect(folder.library().reading(link) == .failure(.tooLarge))
}

import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

/// A folder of its own, removed when the test ends.
private final class Folder {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("aright-shapes-\(UUID().uuidString)")
    var file: URL { url.appendingPathComponent("shapes.json") }

    func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    func library() -> ShapeLibrary { ShapeLibrary(file: file, now: { Date(timeIntervalSince1970: 0) }) }

    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        try? FileManager.default.removeItem(at: url)
    }
}

private let halves = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]

@Test func savedShapesComeBackInOrder() {
    let folder = Folder()
    let first = userShape([.inUse, .app("com.google.Chrome", orNext: true)], seats: halves)
    var second = userShape([.kind(.terminal, orNext: false), .inUse], seats: halves)
    let library = folder.library()
    #expect(library.shapes.isEmpty && library.problem == nil)
    #expect(library.save(first) && library.save(second))
    second.name = "Renamed"
    #expect(library.save(second))
    #expect(folder.library().shapes == [first, second])
    #expect(library.delete(first.id))
    #expect(folder.library().shapes == [second])
}

@Test func aDamagedFileIsMovedAsideAndReported() throws {
    let folder = Folder()
    try folder.write("not a shape file")
    let library = folder.library()
    guard case .unreadable(let kept) = library.problem else {
        Issue.record("no problem reported")
        return
    }
    #expect(try String(contentsOf: kept, encoding: .utf8) == "not a shape file")
    #expect(library.shapes.isEmpty)
    #expect(library.save(userShape([.inUse], seats: [unit(0, 0, 1, 1)])))
    #expect(folder.library().shapes.count == 1)
}

@Test func aNewerVersionIsLeftAloneAndNotOverwritten() throws {
    let folder = Folder()
    let text = #"{"version": 2, "shapes": [], "more": true}"#
    try folder.write(text)
    let library = folder.library()
    #expect(library.problem == .newerVersion)
    #expect(!library.save(userShape([.inUse], seats: [unit(0, 0, 1, 1)])))
    #expect(library.shapes.isEmpty)
    #expect(try String(contentsOf: folder.file, encoding: .utf8) == text)
}

@Test func anInvalidShapeInTheFileIsDroppedAndTheFileKept() throws {
    let folder = Folder()
    let good = userShape([.inUse, .next], seats: halves)
    let bad = userShape([.next, .next], seats: halves)
    let data = try JSONEncoder().encode([good, bad])
    try folder.write(#"{"version": 1, "shapes": "# + String(decoding: data, as: UTF8.self) + "}")
    let library = folder.library()
    #expect(library.shapes == [good])
    guard case .unreadable(let kept) = library.problem else {
        Issue.record("no problem reported")
        return
    }
    #expect(try Data(contentsOf: kept).count > 0)
}

@Test func aFailedWriteKeepsTheOldFile() throws {
    let folder = Folder()
    let first = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    let library = folder.library()
    #expect(library.save(first))
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.url.path)
    #expect(!library.save(userShape([.inUse, .next], seats: halves)))
    #expect(library.problem == .cannotSave)
    #expect(library.shapes == [first])
    #expect(folder.library().shapes == [first])
}

@Test func aShapeThatIsNotValidIsNotSaved() {
    let folder = Folder()
    let library = folder.library()
    #expect(!library.save(userShape([.next], seats: [unit(0, 0, 1, 1)])))
    #expect(library.shapes.isEmpty)
}

import Foundation
import Testing

@testable import ArightCore

private final class Folder {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("aright-items-\(UUID().uuidString)")

    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }

    func file(_ name: String, executable: Bool = false) throws -> String {
        let place = url.appendingPathComponent(name)
        try Data("x".utf8).write(to: place)
        if executable { try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: place.path) }
        return place.path
    }

    func folder(_ name: String) throws -> String {
        let place = url.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        return place.path
    }

    deinit { try? FileManager.default.removeItem(at: url) }
}

@Test func ordinaryThingsMayBeOpened() throws {
    let folder = try Folder()
    #expect(ItemCheck.mayOpen(.app("com.google.Chrome")))
    #expect(ItemCheck.mayOpen(.folder(try folder.folder("work"))))
    #expect(ItemCheck.mayOpen(.folder("~")))
    // A link of the system's own.
    #expect(ItemCheck.mayOpen(.folder("/tmp")))
    #expect(ItemCheck.mayOpen(.file(try folder.file("notes.md"))))
    #expect(ItemCheck.mayOpen(.file(try folder.folder("Project.xcodeproj"))))
    #expect(ItemCheck.mayOpen(.web(try #require(URL(string: "https://example.com/a")))))
}

@Test func thingsThatRunAreNotOpened() throws {
    let folder = try Folder()
    for name in [
        "a.command", "a.TERMINAL", "a.tool", "a.sh", "a.scpt", "a.pkg", "a.webloc", "a.fileloc", "a.afploc", "a.ftploc",
        "a.vncloc", "a.mailloc", "a.newsloc",
    ] {
        #expect(!ItemCheck.mayOpen(.file(try folder.file(name))), "\(name)")
    }
    #expect(!ItemCheck.mayOpen(.file(try folder.file("tool", executable: true))))
    #expect(!ItemCheck.mayOpen(.file(try folder.folder("Evil.app"))))
    #expect(!ItemCheck.mayOpen(.folder(try folder.folder("Other.app"))))
    #expect(!ItemCheck.mayOpen(.folder(try folder.folder("Flow.workflow"))))
}

@Test func aLinkIsJudgedByWhatItPointsAt() throws {
    let folder = try Folder()
    let target = try folder.file("run.command")
    let link = folder.url.appendingPathComponent("notes.txt")
    try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: target)
    #expect(!ItemCheck.mayOpen(.file(link.path)))
}

@Test func onlyWebAddressesAreWebPages() throws {
    for text in ["file:///etc/hosts", "veil://on", "javascript:alert(1)", "https://"] {
        #expect(!ItemCheck.mayOpen(.web(try #require(URL(string: text)))), "\(text)")
    }
}

@Test func whatIsNotThereIsNotOpened() throws {
    let folder = try Folder()
    #expect(!ItemCheck.mayOpen(.folder(folder.url.appendingPathComponent("gone").path)))
    #expect(!ItemCheck.mayOpen(.file("relative.txt")))
    #expect(!ItemCheck.mayOpen(.folder(try folder.file("plain.txt"))))
}

@Test func aCommandBecomesAFileTerminalCanRun() throws {
    let folder = try Folder()
    let first = try #require(CommandFile.write("echo one", in: folder.url))
    #expect(first.pathExtension == "command")
    #expect(try String(contentsOf: first, encoding: .utf8) == "#!/bin/zsh -il\necho one\n")
    let permissions = try FileManager.default.attributesOfItem(atPath: first.path)[.posixPermissions] as? Int
    #expect(permissions == 0o700)
    #expect(CommandFile.write("echo one", in: folder.url) == first)
    #expect(CommandFile.write("echo two", in: folder.url) != first)
}

@Test func aFileThatItsOpenerWouldRunIsKnown() {
    for opener in ["com.apple.Terminal", "org.python.PythonLauncher", "com.apple.ScriptEditor2", "com.apple.installer"]
    {
        #expect(ItemCheck.runs(whenOpenedBy: opener), "\(opener)")
    }
    #expect(!ItemCheck.runs(whenOpenedBy: "com.microsoft.VSCode"))
}

@Test func aPathWithHiddenCharactersIsNotOpened() throws {
    let folder = try Folder()
    #expect(!ItemCheck.mayOpen(.file(try folder.file("a\u{202E}txt.md"))))
    // The system's own screenshot names use a narrow space.
    #expect(ItemCheck.mayOpen(.file(try folder.file("Shot 3.45\u{202F}PM.png"))))
}

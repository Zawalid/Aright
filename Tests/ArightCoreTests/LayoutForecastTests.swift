import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let files = "com.apple.finder"

@Test func aForecastSaysWhatOpensMovesWaitsAndHides() {
    let saved = layout(
        seats: [chrome, "claude"], items: [.folder("~"), .command("ls")], hidesOthers: true, kept: ["music"])
    let forecast = LayoutForecast(saved, open: ["claude", "mail", "music", files]) { item in
        if case .folder = item { files } else { nil }
    }
    #expect(forecast.launches == [chrome])
    #expect(forecast.places == ["claude"])
    #expect(forecast.opens == [.folder("~")])
    #expect(forecast.held == [.command("ls")])
    // Finder shows the folder, so it stays.
    #expect(forecast.hides == ["mail"])
}

@Test func withoutHidingNothingIsHidden() {
    let forecast = LayoutForecast(layout(seats: [chrome, nil]), open: [chrome, "mail"]) { _ in nil }
    #expect(forecast.hides.isEmpty && forecast.launches.isEmpty && forecast.places == [chrome])
}

private func scratchFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("aright-drop-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@Test func whatIsDroppedBecomesTheRightKindOfItem() throws {
    let folder = try scratchFolder()
    let file = folder.appendingPathComponent("notes.txt")
    try Data("a".utf8).write(to: file)
    let app = folder.appendingPathComponent("Thing.app")
    try FileManager.default.createDirectory(
        at: app.appendingPathComponent("Contents"), withIntermediateDirectories: true)
    try Data(
        #"<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>a.thing</string></dict></plist>"#
            .utf8
    ).write(to: app.appendingPathComponent("Contents/Info.plist"))
    #expect(OpenItem.dropped(folder) == .folder(folder.path))
    #expect(OpenItem.dropped(file) == .file(file.path))
    #expect(OpenItem.dropped(app) == .app("a.thing"))
    // A shared file must not name the person.
    #expect(OpenItem.dropped(FileManager.default.homeDirectoryForCurrentUser) == .folder("~"))
    let page = try #require(URL(string: "https://example.com/a"))
    #expect(OpenItem.dropped(page) == .web(page))
    #expect(OpenItem.dropped(try #require(URL(string: "mailto:someone@example.com"))) == nil)
    #expect(OpenItem.dropped(folder.appendingPathComponent("gone")) == nil)
}

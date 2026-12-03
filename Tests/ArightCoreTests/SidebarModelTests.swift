import Foundation
import Testing

@testable import ArightCore

private let entries = [
    SidebarEntry(target: .layout(UUID()), name: "Shipping"),
    SidebarEntry(target: .automation(UUID()), name: "Calls"),
    SidebarEntry(target: .app("com.apple.Notes"), name: "Notes"),
    SidebarEntry(target: .shape(UUID()), name: "Wide desk"),
]

@MainActor
@Test func searchingFindsByAnyPartOfTheNameWhateverItsCase() {
    let model = SidebarModel(defaults: Suite().defaults)
    #expect(model.found(in: entries) == entries)
    model.query = "  ES "
    #expect(model.found(in: entries).map(\.name) == ["Notes", "Wide desk"])
    #expect(model.isSearching)
    model.query = "zzz"
    #expect(model.found(in: entries).isEmpty)
    #expect(model.highlighted(in: entries) == nil)
}

@MainActor
@Test func theArrowsMoveThroughWhatWasFoundAndStopAtTheEnds() {
    let model = SidebarModel(defaults: Suite().defaults)
    #expect(model.highlighted(in: entries) == nil)
    model.query = "s"
    #expect(model.highlighted(in: entries)?.name == "Shipping")
    model.moveHighlight(by: 1, in: entries)
    #expect(model.highlighted(in: entries)?.name == "Calls")
    for _ in 0..<9 { model.moveHighlight(by: 1, in: entries) }
    #expect(model.highlighted(in: entries)?.name == "Wide desk")
    for _ in 0..<9 { model.moveHighlight(by: -1, in: entries) }
    #expect(model.highlighted(in: entries)?.name == "Shipping")
    model.moveHighlight(by: 2, in: entries)
    model.query = "no"
    #expect(model.highlighted(in: entries)?.name == "Notes")
}

@MainActor
@Test func whatWasFoldedHiddenAndWidenedStaysThatWay() {
    let suite = Suite()
    let model = SidebarModel(defaults: suite.defaults)
    #expect(!model.isHidden && model.width == SidebarModel.usualWidth && !model.isFolded(.shapes))
    model.fold(.shapes)
    model.isHidden = true
    model.setWidth(260)
    let again = SidebarModel(defaults: suite.defaults)
    #expect(again.isHidden && again.width == 260 && again.isFolded(.shapes) && !again.isFolded(.layouts))
    again.fold(.shapes)
    #expect(!SidebarModel(defaults: suite.defaults).isFolded(.shapes))
}

@MainActor
@Test func theWidthStaysWithinWhatCanBeRead() {
    let model = SidebarModel(defaults: Suite().defaults)
    model.setWidth(20)
    #expect(model.width == SidebarModel.widths.lowerBound)
    model.setWidth(900)
    #expect(model.width == SidebarModel.widths.upperBound)
}

@MainActor
@Test func nothingIsFoldedAwayWhileSearching() {
    let model = SidebarModel(defaults: Suite().defaults)
    model.fold(.layouts)
    model.query = "ship"
    #expect(!model.isFolded(.layouts))
    model.query = ""
    #expect(model.isFolded(.layouts))
}

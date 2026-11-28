import Foundation
import Testing

@testable import ArightCore

private func route(_ text: String) -> Route? {
    URL(string: text).flatMap { Route(url: $0) }
}

@Test func linksMapToRoutes() {
    #expect(route("aright://arrange") == .arrange)
    #expect(route("aright://putback") == .putBack)
    #expect(route("aright://open") == .open)
}

@Test func otherLinksAreIgnored() {
    #expect(route("other://arrange") == nil)
    #expect(route("aright://quit") == nil)
    #expect(route("aright://") == nil)
}

@Test func labelsForOutcomes() {
    #expect(
        Messages.text(for: .arranged(ShapeMap(entries: [], current: 0, group: 1, groups: 1, windows: []))) == nil)
    #expect(Messages.text(for: .nothingToArrange) == "Nothing to arrange")
    #expect(Messages.text(for: .nothingToPutBack) == "Nothing to put back")
    #expect(Messages.text(for: .restored) == nil)
    #expect(Messages.text(for: .needsPermission) == nil)
}

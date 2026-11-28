import Foundation
import Testing

@testable import ArightSystem

// Accessibility calls on our own windows run AppKit inside this process, which traps off the main thread.
@Test func ownProcessWorkRunsOnTheMainThread() async {
    #expect(await AXWindowSystem.perform(for: getpid()) { Thread.isMainThread })
}

@Test func otherProcessWorkStaysOffTheMainThread() async {
    #expect(await AXWindowSystem.perform(for: getpid() + 1) { Thread.isMainThread } == false)
}

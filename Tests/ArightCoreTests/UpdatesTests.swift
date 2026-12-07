import Foundation
import Testing

@testable import ArightCore

private func encoded(_ count: Int) -> String {
    Data(repeating: 7, count: count).base64EncodedString()
}

@Test func nothingAndThePlaceholderAreNotAKey() {
    #expect(!UpdateKey.isReal(nil))
    #expect(!UpdateKey.isReal(""))
    #expect(!UpdateKey.isReal("   "))
    #expect(!UpdateKey.isReal("REPLACE_WITH_PUBLIC_KEY"))
}

@Test func onlyThirtyTwoBytesAreAKey() {
    #expect(!UpdateKey.isReal(encoded(31)))
    #expect(!UpdateKey.isReal(encoded(33)))
    #expect(UpdateKey.isReal(encoded(32)))
    #expect(UpdateKey.isReal("  \(encoded(32))\n"))
}

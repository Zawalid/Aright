import Foundation
import Testing

@testable import ArightCore

@Test(arguments: [
    ("example.com", "https://example.com"), ("example.com/a:b", "https://example.com/a:b"),
    ("localhost:3000", "http://localhost:3000"), ("localhost:3000/x", "http://localhost:3000/x"),
    ("example.com:8080", "https://example.com:8080"), ("https://a.com", "https://a.com"),
    ("shortcuts://run-shortcut?name=Focus", "shortcuts://run-shortcut?name=Focus"),
    ("veil://on", "veil://on"), ("mailto:a@b.com", "mailto:a@b.com"), (" example.com ", "https://example.com"),
])
func whatIsTypedBecomesTheAddressMeant(_ typed: String, _ address: String) {
    #expect(LinkText.url(from: typed)?.absoluteString == address)
}

@Test func nothingTypedIsNoAddress() {
    #expect(LinkText.url(from: "  ") == nil)
}

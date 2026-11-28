import ArightCore
import CoreGraphics
import Testing

@testable import ArightSystem

private let frame = CGRect(x: 100, y: 100, width: 400, height: 300)

private func server(_ number: UInt32, pid: pid_t, dx: CGFloat) -> ServerWindow {
    ServerWindow(id: WindowID(raw: number), pid: pid, frame: frame.offsetBy(dx: dx, dy: 0))
}

@Test func nearestFrameOfTheSameAppMatches() {
    let list = [server(1, pid: 7, dx: 2), server(2, pid: 7, dx: 1), server(3, pid: 8, dx: 0)]
    #expect(Matching.match(frame: frame, pid: 7, in: list) == WindowID(raw: 2))
}

@Test func anotherAppOrAFarFrameDoesNotMatch() {
    #expect(Matching.match(frame: frame, pid: 9, in: [server(1, pid: 7, dx: 0)]) == nil)
    #expect(Matching.match(frame: frame, pid: 7, in: [server(1, pid: 7, dx: 3)]) == nil)
}

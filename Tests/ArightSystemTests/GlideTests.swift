import CoreGraphics
import Testing

@testable import ArightSystem

private let from = CGRect(x: 0, y: 0, width: 200, height: 100)
private let to = CGRect(x: 800, y: 400, width: 600, height: 500)

@Test func glideEndsOnTheTarget() {
    let frames = Glide.frames(from: from, to: to, steps: 8)
    #expect(frames.count == 8)
    #expect(frames.last == to)
}

@Test func glideOnlyMovesForwardAndEasesOut() {
    let xs = [from.minX] + Glide.frames(from: from, to: to, steps: 8).map(\.minX)
    let jumps = zip(xs.dropFirst(), xs).map { $0 - $1 }
    #expect(jumps.allSatisfy { $0 > 0 })
    #expect(zip(jumps.dropFirst(), jumps).allSatisfy { $0 <= $1 })
}

@Test func nothingToGlideGivesTheTarget() {
    #expect(Glide.frames(from: to, to: to, steps: 8) == [to])
    #expect(Glide.frames(from: from, to: to, steps: 1) == [to])
}

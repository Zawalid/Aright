import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private func start(_ count: UInt32, preferred: [Int: ShapeID] = [:]) -> CycleState {
    CycleState.start(
        ordered: (1...count).map(id), screen: mainScreen.id, orientation: .landscape,
        preferred: { preferred[$0].map(ShapeRef.builtIn) })
}

@Test func threeWindowsGiveFourSteps() {
    let state = start(3)
    #expect(
        state.steps.map(\.shape) == [
            .builtIn(.threeDefault), .builtIn(.threeColumns), .builtIn(.threeMirrored), .builtIn(.threeTop),
        ])
    #expect(state.steps.allSatisfy { $0.group == [id(1), id(2), id(3)] })
    #expect(state.index == 0)
    #expect(state.focused == id(1))
}

@Test func waitingWindowsFollowInGroups() {
    let state = start(6)
    #expect(state.steps.count == 8)
    #expect(state.steps[0].group == [id(1), id(2), id(3), id(4)])
    for step in state.steps[4...] {
        #expect(step.group == [id(1), id(5), id(6)])
    }
    #expect(state.steps[4].shape == .builtIn(.threeDefault))
}

@Test func oneWindowGivesTwoSteps() {
    #expect(start(1).steps.map(\.shape) == [.builtIn(.oneFull), .builtIn(.oneCentered)])
}

@Test func preferredShapeLeadsEveryGroupOfThatCount() {
    let state = start(7, preferred: [4: .fourGrid])
    #expect(state.steps[0].shape == .builtIn(.fourGrid))
    #expect(state.steps[4].shape == .builtIn(.fourGrid))
    #expect(state.steps[4].group == [id(1), id(5), id(6), id(7)])
}

private let placed: [WindowID: CGRect] = [
    id(1): CGRect(x: 0, y: 0, width: 690, height: 1000), id(2): CGRect(x: 690, y: 0, width: 310, height: 1000),
]

private func continuing(
    frames change: (inout [WindowID: CGRect]) -> Void = { _ in }, focused: UInt32 = 1, screen: ScreenInfo = mainScreen
) -> Bool {
    var state = CycleState.start(
        ordered: [id(1), id(2), id(3)], screen: mainScreen.id, orientation: .landscape, preferred: { _ in nil })
    state.applied = placed
    var frames = placed
    frames[id(3)] = CGRect(x: 5, y: 5, width: 100, height: 100)
    change(&frames)
    return state.continues(screen: screen.id, focused: id(focused), frames: frames)
}

@Test func untouchedWindowsContinue() {
    #expect(continuing())
    #expect(continuing { $0[id(2)]?.origin.x += 2 })
    #expect(continuing { $0[id(3)]?.origin.x += 300 })
}

@Test func anyChangeStartsAfresh() {
    #expect(!continuing { $0[id(2)]?.origin.x += 3 })
    #expect(!continuing(focused: 2))
    #expect(!continuing { $0[id(4)] = .zero })
    #expect(!continuing { $0[id(3)] = nil })
    #expect(!continuing(screen: sideScreen))
}

@Test func nothingAppliedNeverContinues() {
    let state = start(2)
    #expect(!state.continues(screen: mainScreen.id, focused: id(1), frames: [id(1): .zero, id(2): .zero]))
}

@Test func sixPerScreenMakesGroupsOfFiveOthers() {
    let state = CycleState.start(
        ordered: (1...8).map(id), screen: mainScreen.id, orientation: .landscape, perScreen: 6,
        preferred: { _ in nil })
    #expect(state.steps.first?.group == (1...6).map(id))
    #expect(state.steps.last?.group == [id(1), id(7), id(8)])
    #expect(state.steps.count == 7)
}

@Test func aPersonsShapeAppearsOnceAfterTheFirstGroup() {
    let mine = UUID()
    let state = CycleState.start(
        ordered: (1...6).map(id), screen: mainScreen.id, orientation: .landscape, custom: [mine],
        preferred: { _ in nil })
    #expect(state.steps.map(\.groupIndex) == [0, 0, 0, 0, nil, 1, 1, 1, 1])
    #expect(state.steps[4].shape == .user(mine))
    #expect(state.steps[4].group == (1...6).map(id))
}

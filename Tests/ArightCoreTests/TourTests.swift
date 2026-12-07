import Testing

@testable import ArightCore

@MainActor @Test func aTourStartsAtTheWelcomeAndIsRunning() {
    let tour = TourModel()
    #expect(!tour.isRunning && tour.stop == nil)
    tour.start()
    #expect(tour.isRunning && tour.stop == .welcome && tour.isFirst)
}

@MainActor @Test func nextGoesThroughEveryStopInOrderAndEndsAfterTheLast() {
    let tour = TourModel()
    tour.start()
    var seen: [TourStop] = []
    while let stop = tour.stop {
        seen.append(stop)
        tour.next()
    }
    #expect(seen == TourStop.allCases)
    #expect(!tour.isRunning)
}

@MainActor @Test func backStopsAtTheFirstStop() {
    let tour = TourModel()
    tour.start()
    tour.back()
    #expect(tour.stop == .welcome)
    tour.next()
    tour.next()
    tour.back()
    #expect(tour.stop == .sidebar)
}

@MainActor @Test func theNumberAndTheCountSayHowFarOneIs() {
    let tour = TourModel()
    tour.start()
    #expect(tour.number == 1 && tour.count == TourStop.allCases.count)
    tour.next()
    #expect(tour.number == 2)
    #expect(!tour.isLast)
    tour.jump(to: .comeBack)
    #expect(tour.isLast)
}

@MainActor @Test func finishingEndsItAtOnceAndItCanStartAgain() {
    let tour = TourModel()
    tour.start()
    tour.next()
    tour.finish()
    #expect(!tour.isRunning)
    tour.next()
    #expect(!tour.isRunning)
    tour.start()
    #expect(tour.stop == .welcome)
}

@MainActor @Test func startingAtAStopBeginsThereAndGoingBackStillWorks() {
    let tour = TourModel()
    tour.start(at: .layouts)
    #expect(tour.stop == .layouts)
    tour.back()
    #expect(tour.stop == .shapes)
}

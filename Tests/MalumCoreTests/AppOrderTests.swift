import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct AppOrderTests {
    @Test func nothingInFrontYetHasNoPrevious() {
        #expect(AppOrder().previous(before: nil) == nil)
    }

    @Test func onlyTheFrontAppHasNoPrevious() {
        var order = AppOrder()
        order.activated(1)
        #expect(order.previous(before: 1) == nil)
    }

    @Test func previousIsTheAppInFrontBefore() {
        var order = AppOrder()
        order.activated(1)
        order.activated(2)
        #expect(order.previous(before: 2) == 1)
    }

    @Test func switchingBackAndForthSwapsTheTwo() {
        var order = AppOrder()
        for pid: Int32 in [1, 2, 3, 2] {
            order.activated(pid)
        }
        #expect(order.previous(before: 2) == 3)
        order.activated(3)
        #expect(order.previous(before: 3) == 2)
    }

    @Test func quitAppIsSkipped() {
        var order = AppOrder()
        for pid: Int32 in [1, 2, 3] {
            order.activated(pid)
        }
        order.quit(2)
        #expect(order.previous(before: 3) == 1)
    }

    @Test func frontAppItDoesNotKnowGivesTheMostRecent() {
        var order = AppOrder()
        order.activated(1)
        order.activated(2)
        #expect(order.previous(before: 9) == 2)
    }
}

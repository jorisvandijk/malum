import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct SwitcherSequenceTests {
    @Test func openHoldsCommandAndKeepsTheTabWaiting() {
        var sequence = SwitcherSequence()
        #expect(sequence.open([[.cmd]]) == [.commandDown])
    }

    @Test func tabGoesOutWhenDue() {
        var sequence = SwitcherSequence()
        _ = sequence.open([[.cmd]])
        #expect(sequence.tabDue() == [.tab([.cmd])])
    }

    @Test func tabGoesOutOnlyOnce() {
        var sequence = SwitcherSequence()
        _ = sequence.open([[.cmd]])
        _ = sequence.tabDue()
        #expect(sequence.tabDue().isEmpty)
        #expect(sequence.close() == [.commandUp])
    }

    @Test func closeBeforeTheTabIsDueSendsTheTabBeforeCommandUp() {
        var sequence = SwitcherSequence()
        _ = sequence.open([[.cmd, .shift]])
        #expect(sequence.close() == [.tab([.cmd, .shift]), .commandUp])
        #expect(sequence.tabDue().isEmpty)
    }

    @Test func openWithATabStillWaitingSendsThatTabFirst() {
        var sequence = SwitcherSequence()
        _ = sequence.open([[.cmd]])
        #expect(sequence.open([[.cmd, .shift]]) == [.tab([.cmd]), .commandDown])
        #expect(sequence.tabDue() == [.tab([.cmd, .shift])])
    }

    @Test func everyTabGoesOutInOrder() {
        var sequence = SwitcherSequence()
        _ = sequence.open([[.cmd], [.cmd, .shift]])
        #expect(sequence.tabDue() == [.tab([.cmd]), .tab([.cmd, .shift])])
        #expect(sequence.close() == [.commandUp])
    }

    @Test func tabDueWithNothingOpenSendsNothing() {
        var sequence = SwitcherSequence()
        #expect(sequence.tabDue().isEmpty)
    }

    @Test func closeWithNothingOpenOnlyLetsGoOfCommand() {
        var sequence = SwitcherSequence()
        #expect(sequence.close() == [.commandUp])
    }
}

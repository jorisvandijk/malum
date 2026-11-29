import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct KeyActionTests {
    @Test func textStartingWithMalumIsAModuleAction() {
        #expect(KeyAction("malum.split_right") == .module("split_right"))
    }

    @Test func otherTextIsAnAppByName() {
        #expect(KeyAction("bitwarden") == .app("bitwarden"))
        #expect(KeyAction("launcher") == .app("launcher"))
    }

    @Test func emptyTextIsNoAction() {
        #expect(KeyAction("") == nil)
        #expect(KeyAction("malum.") == nil)
    }
}

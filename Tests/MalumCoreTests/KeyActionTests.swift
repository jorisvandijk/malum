import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct KeyActionTests {
    @Test func textWithADotIsAnApp() {
        #expect(KeyAction("com.apple.finder") == .app("com.apple.finder"))
    }

    @Test func textStartingWithMalumIsAModuleAction() {
        #expect(KeyAction("malum.split_right") == .module("split_right"))
        #expect(!KeyAction.isBare("malum.split_right"))
    }

    @Test func textWithoutADotIsABareModuleAction() {
        #expect(KeyAction("clipboard_history") == .module("clipboard_history"))
        #expect(KeyAction.isBare("clipboard_history"))
        #expect(!KeyAction.isBare("com.apple.finder"))
    }

    @Test func emptyTextIsNoAction() {
        #expect(KeyAction("") == nil)
        #expect(KeyAction("malum.") == nil)
    }
}

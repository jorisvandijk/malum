/// The order the app switcher's keys go out in, so macOS sees cmd held before the tab that opens it.
///
/// macOS sometimes ignores a tab that arrives in the same instant as the cmd before it, and the tab
/// then reaches the front app as a plain tab. So the tab waits `tabDelaySeconds` after cmd goes
/// down, as it does when someone presses cmd+tab by hand. Letting go before then sends the waiting
/// tab first, so cmd never goes up before its tab.
///
/// It does no I/O: the event tap posts the keys it hands out.
public struct SwitcherSequence: Sendable {
    /// How long the tab waits after cmd goes down, in seconds.
    public static let tabDelaySeconds = 0.015

    /// The modifiers of the tab that waits to go out, if one does.
    private var waitingTab: Set<Modifier>?

    /// Nothing waiting.
    public init() {}

    /// Opens the app switcher: cmd goes down now, and a tab with `modifiers` once `tabDue` is
    /// called. A tab still waiting from before goes out first.
    public mutating func open(_ modifiers: Set<Modifier>) -> [SwitcherKey] {
        let waiting = sendWaitingTab()
        waitingTab = modifiers
        return waiting + [.commandDown]
    }

    /// The waiting tab, once `tabDelaySeconds` have passed. Nothing when it went out already.
    public mutating func tabDue() -> [SwitcherKey] {
        sendWaitingTab()
    }

    /// Closes the app switcher, which picks the app: the waiting tab if there is one, then cmd up.
    public mutating func close() -> [SwitcherKey] {
        sendWaitingTab() + [.commandUp]
    }

    /// The waiting tab, which no longer waits.
    private mutating func sendWaitingTab() -> [SwitcherKey] {
        guard let modifiers = waitingTab else { return [] }
        waitingTab = nil
        return [.tab(modifiers)]
    }
}

/// One key the app switcher gets, in the order `SwitcherSequence` hands them out.
public enum SwitcherKey: Equatable, Sendable {
    /// Left cmd goes down and stays down.
    case commandDown
    /// Tab goes down and straight back up, with these modifiers.
    case tab(Set<Modifier>)
    /// Left cmd goes up.
    case commandUp
}

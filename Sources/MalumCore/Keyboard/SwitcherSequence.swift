/// The order the app switcher's keys go out in, so macOS sees cmd held before the tab that opens it.
///
/// macOS sometimes ignores a tab that arrives in the same instant as the cmd before it, and the tab
/// then reaches the front app as a plain tab. So the tabs wait `tabDelaySeconds` after cmd goes
/// down, as they do when someone presses cmd+tab by hand. Letting go before then sends the waiting
/// tabs first, so cmd never goes up before its tabs.
///
/// It does no I/O: the event tap posts the keys it hands out.
public struct SwitcherSequence: Sendable {
    /// How long the tab waits after cmd goes down, in seconds.
    public static let tabDelaySeconds = 0.015

    /// The modifiers of each tab that waits to go out, in order.
    private var waitingTabs: [Set<Modifier>] = []

    /// Nothing waiting.
    public init() {}

    /// Opens the app switcher: cmd goes down now, and a tab for each of `tabs`, in order, once
    /// `tabDue` is called. Tabs still waiting from before go out first.
    public mutating func open(_ tabs: [Set<Modifier>]) -> [SwitcherKey] {
        let waiting = sendWaitingTabs()
        waitingTabs = tabs
        return waiting + [.commandDown]
    }

    /// The waiting tabs, once `tabDelaySeconds` have passed. Nothing when they went out already.
    public mutating func tabDue() -> [SwitcherKey] {
        sendWaitingTabs()
    }

    /// Closes the app switcher, which picks the app: the waiting tabs if there are any, then cmd up.
    public mutating func close() -> [SwitcherKey] {
        sendWaitingTabs() + [.commandUp]
    }

    /// The waiting tabs, which no longer wait.
    private mutating func sendWaitingTabs() -> [SwitcherKey] {
        defer { waitingTabs = [] }
        return waitingTabs.map(SwitcherKey.tab)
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

import CoreGraphics
import MalumCore

/// The key events Malum posts itself: the app switcher's keys as `SwitcherSequence` orders them,
/// and cmd+V for the clipboard history.
///
/// Each one carries `marker`, so the tap lets its own events through untouched.
enum SyntheticKeys {
    /// Marks Malum's own events in their source's user data: "MALM" in ASCII.
    static let marker: Int64 = 0x4D41_4C4D

    /// Whether `event` is one the tap posted itself.
    static func isOwn(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == marker
    }

    /// Posts `keys` for the app switcher, in their order. They come from a source with the
    /// keyboard's own state, so macOS counts the cmd as held down, as it does a cmd pressed by hand.
    static func send(_ keys: [SwitcherKey]) {
        guard !keys.isEmpty else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        for key in keys {
            switch key {
            case .commandDown:
                holdCommand(true, from: source)
            case .tab(let modifiers):
                pressTab(modifiers, from: source)
            case .commandUp:
                holdCommand(false, from: source)
            }
        }
    }

    /// Presses and lets go of cmd+V, which pastes in the front app.
    static func paste() {
        guard let paste = Key.paste else { return }
        for down in [true, false] {
            guard let key = CGEvent(keyboardEventSource: nil, virtualKey: paste.keyCode, keyDown: down) else {
                continue
            }
            key.flags = Modifier.flags(key.flags, holding: [.cmd])
            post(key)
        }
    }

    /// Presses and lets go of tab with `modifiers`. The tab is let go straight away, as a held tab
    /// makes the switcher race through the apps.
    private static func pressTab(_ modifiers: Set<Modifier>, from source: CGEventSource?) {
        for down in [true, false] {
            guard let tab = CGEvent(keyboardEventSource: source, virtualKey: Key.tab.keyCode, keyDown: down) else {
                continue
            }
            tab.flags = Modifier.flags(tab.flags, holding: modifiers)
            post(tab)
        }
    }

    /// Presses left cmd when `down`, or lets it go, as a modifier change.
    private static func holdCommand(_ down: Bool, from source: CGEventSource?) {
        guard let command = CGEvent(keyboardEventSource: source, virtualKey: Key.leftCommand.keyCode, keyDown: down)
        else { return }
        command.type = .flagsChanged
        command.flags = Modifier.flags(command.flags, holding: down ? [.cmd] : [])
        post(command)
    }

    /// Marks `event` as Malum's own and posts it where the tap sees it, first in line.
    private static func post(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: marker)
        event.post(tap: .cghidEventTap)
    }
}

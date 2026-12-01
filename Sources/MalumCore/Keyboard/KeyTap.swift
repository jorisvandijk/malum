import Foundation

// Linux's Foundation has the geometry types; on macOS they come from CoreGraphics.
#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// What the event tap does with each keyboard event: one event in, one decision out.
///
/// The hyper key arrives as `KeyMapping.hyperTarget`. It's swallowed, and while it's held every
/// other key gets all four modifiers, so other apps see a normal hyper combination. A shortcut a
/// module handles runs once, never on repeat, and its key-up is swallowed too. A quick hyper+tab,
/// one tab and then hyper let go, switches back to the app that was in front before, without the
/// app switcher, since macOS sometimes ignores the cmd+tab Malum posts. A second tab, or shift, opens
/// the app switcher as cmd+tab does, and keeps it open until the hyper key is let go. A click with the
/// hyper key held, when a module takes drags, is swallowed with the drag that follows, which goes to
/// that module instead; without hyper, clicks pass.
///
/// It does no I/O, so the tap callback stays within its budget.
struct KeyTap: Sendable {
    /// What the hyper key holds down.
    private static let hyper = Set(Modifier.allCases)
    /// What the app switcher is held open with.
    private static let switcher: Set<Modifier> = [.cmd]

    /// Where each shortcut goes.
    private let registry: HotkeyRegistry
    /// Whether a hyper key is set, so F18 is the hyper key and not a key of its own.
    private let hasHyperKey: Bool
    /// Whether the hyper key is held down.
    private var hyperHeld = false
    /// How far hyper+tab got while the hyper key is held.
    private var switching = SwitchState.idle
    /// Keys whose key-down was swallowed, so their repeats and key-up are swallowed too.
    private var swallowed: Set<UInt16> = []
    /// Where the pointer was last seen in a hyper drag, or nil when there's none.
    private var dragLocation: CGPoint?

    /// Starts with nothing held, sending shortcuts to `registry`, with `hyperKey` from `keyboard.toml`.
    init(registry: HotkeyRegistry, hyperKey: Key?) {
        self.registry = registry
        hasHyperKey = hyperKey != nil
    }

    /// What to do with `event`.
    mutating func decide(_ event: TapEvent) -> TapDecision {
        switch event {
        case .key(let press):
            return decide(press)
        case .modifiersChanged(let held):
            // Shift, to go back through the apps, must not look like cmd let go.
            guard switching == .open else { return .pass }
            return .passAs(held.union(Self.switcher))
        case .pointer(let drag):
            return decide(drag)
        case .switchedOff:
            swallowed.removeAll()
            // A drag and the app switcher never run together, so at most one is left to end.
            if letGo() == .open {
                return .closeSwitcher
            }
            guard let location = dragLocation else { return .pass }
            dragLocation = nil
            return .drag(PointerDrag(.ended, at: location))
        }
    }

    /// What to do with `drag`: a drag that starts with the hyper key held goes to the module that
    /// takes drags until the button is let go, even when hyper is let go first. Any other passes.
    private mutating func decide(_ drag: PointerDrag) -> TapDecision {
        switch drag.phase {
        case .began:
            guard hyperHeld, switching == .idle, registry.takesDrags else { return .pass }
        case .moved:
            guard dragLocation != nil else { return .pass }
        case .ended:
            guard dragLocation != nil else { return .pass }
        }
        dragLocation = drag.phase == .ended ? nil : drag.location
        return .drag(drag)
    }

    /// What to do with `press`.
    private mutating func decide(_ press: KeyPress) -> TapDecision {
        if hasHyperKey, press.keyCode == KeyMapping.hyperTarget.keyCode {
            return hyperKey(press)
        }
        guard press.isDown else { return release(press) }
        if switching == .waiting, press.keyCode != Key.tab.keyCode {
            // hyper is in use for something else now, so letting it go mustn't switch apps.
            switching = .idle
        }
        if press.isRepeat, swallowed.contains(press.keyCode) {
            return .swallow
        }
        if let target = target(of: press) {
            swallowed.insert(press.keyCode)
            guard press.isRepeat else { return .run(target) }
            return .swallow
        }
        guard hyperHeld else { return .pass }
        if switching != .open, dragLocation == nil, press.keyCode == Key.tab.keyCode {
            return tab(press)
        }
        return passHeld(press)
    }

    /// Holds the hyper key down or lets it go, swallowing it either way.
    private mutating func hyperKey(_ press: KeyPress) -> TapDecision {
        guard !press.isDown else {
            hyperHeld = true
            return .swallow
        }
        switch letGo() {
        case .idle: return .swallow
        case .waiting: return .switchBack
        case .open: return .closeSwitcher
        }
    }

    /// Swallows the key-up of a swallowed key-down, and adds what the hyper key holds to the others.
    private mutating func release(_ press: KeyPress) -> TapDecision {
        guard swallowed.remove(press.keyCode) == nil else { return .swallow }
        guard hyperHeld else { return .pass }
        return passHeld(press)
    }

    /// The tab in `press`, with the hyper key held and the app switcher not open yet. A first plain
    /// tab waits to see whether hyper is let go, which switches back. A second tab, or one with
    /// shift, opens the app switcher with every tab so far.
    private mutating func tab(_ press: KeyPress) -> TapDecision {
        swallowed.insert(press.keyCode)
        let modifiers = Self.switcherModifiers(press)
        let tabs: [Set<Modifier>]
        switch switching {
        case .idle where modifiers == Self.switcher:
            switching = .waiting
            return .swallow
        case .idle, .open:
            tabs = [modifiers]
        case .waiting:
            tabs = [Self.switcher, modifiers]
        }
        switching = .open
        return .openSwitcher(tabs)
    }

    /// `press` with the hyper key held: as cmd while the app switcher is open, as hyper otherwise.
    private func passHeld(_ press: KeyPress) -> TapDecision {
        guard switching == .open else { return .passAs(Self.hyper) }
        return .passAs(Self.switcherModifiers(press))
    }

    /// The shortcut `press` makes, or nil when no module has it. A key with no modifiers is never one.
    private func target(of press: KeyPress) -> HotkeyTarget? {
        let modifiers = hyperHeld ? Self.hyper : press.modifiers
        guard !modifiers.isEmpty, let key = Key.coded(press.keyCode) else { return nil }
        return registry.target(for: Hotkey(modifiers: modifiers, key: key))
    }

    /// Lets go of the hyper key and of hyper+tab. Says how far hyper+tab had got.
    private mutating func letGo() -> SwitchState {
        let wasSwitching = switching
        hyperHeld = false
        switching = .idle
        return wasSwitching
    }

    /// cmd for the app switcher, with shift when `press` holds it, which goes back through the apps.
    private static func switcherModifiers(_ press: KeyPress) -> Set<Modifier> {
        press.modifiers.contains(.shift) ? switcher.union([.shift]) : switcher
    }
}

/// How far hyper+tab got while the hyper key is held.
private enum SwitchState: Equatable {
    /// No tab yet.
    case idle
    /// One plain tab, which switches back when hyper is let go without another tab.
    case waiting
    /// The app switcher is open.
    case open
}

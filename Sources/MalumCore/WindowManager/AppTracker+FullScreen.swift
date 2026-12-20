/// Full screen: with `full_screen` on, an app's one managed window goes in macOS's full screen, and
/// a second one takes them out so they share the area again.
extension AppTracker {
    /// How long a window gets to go in or out of full screen before it's asked again, since macOS
    /// animates the change and the window still says its old state meanwhile.
    private static let fullScreenSettleSeconds = 2
    /// `fullScreenSettleSeconds` as a span of time.
    private static let fullScreenSettle = Duration.seconds(fullScreenSettleSeconds)

    /// Whether the app's windows are in full screen, so hiding the app would make macOS leave its
    /// Space for the desktop.
    var isInFullScreen: Bool {
        config.fillsFullScreen && windows.contains { $0.window.facts.isFullScreen }
    }

    /// Whether `tracked`, missing from the app's window list, is in full screen on a Space of its
    /// own: macOS lists only the windows on the Space in view, so it's still there and still counts.
    /// One just asked in counts too, while it moves to its Space. A closed one answers nothing.
    func isOnOwnSpace(_ tracked: TrackedWindow) -> Bool {
        guard config.fillsFullScreen else { return false }
        let facts = tracked.window.facts
        return facts.isFullScreen || (tracked.madeFullScreen && facts.role != nil)
    }

    /// Whether `managed` is one window that goes in full screen, which is then put there. With more
    /// than one, those in full screen are taken out, so they can share the area.
    func showsFullScreen(_ managed: [TrackedWindow]) -> Bool {
        guard config.fillsFullScreen else { return false }
        guard managed.count == 1, let only = managed.first else {
            for tracked in managed where tracked.window.facts.isFullScreen {
                setFullScreen(tracked, false)
            }
            return false
        }
        if !only.window.facts.isFullScreen {
            setFullScreen(only, true)
        }
        return true
    }

    /// Takes the windows it put in full screen out again when the setting goes off. Left out, they
    /// stay as they are.
    func settingsChanged(from old: WindowManagerConfig) {
        guard old.fillsFullScreen, config.fullScreen == false else { return }
        for tracked in windows where tracked.madeFullScreen && tracked.window.facts.isFullScreen {
            setFullScreen(tracked, false)
        }
    }

    /// Asks `tracked` to go in or out of full screen, unless it was just asked the same. A window
    /// that comes out is laid out again once macOS is done.
    private func setFullScreen(_ tracked: TrackedWindow, _ isOn: Bool) {
        let now = scheduler.now
        if let asked = tracked.fullScreenAsked, tracked.madeFullScreen == isOn,
            asked.duration(to: now) < Self.fullScreenSettle
        {
            return
        }
        tracked.fullScreenAsked = now
        tracked.madeFullScreen = isOn
        tracked.forgetPlace()
        tracked.window.setFullScreen(isOn)
        log.report(.fullScreen(tracked.window.facts.title, of: app.name, isOn: isOn))
        guard !isOn else { return }
        scheduler.after(Self.fullScreenSettle) { [weak self] in self?.reconcile() }
    }
}

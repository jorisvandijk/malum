import Foundation
import Testing

@testable import MalumCore

// Linux's Foundation has the geometry types; on macOS they come from CoreGraphics.
#if canImport(CoreGraphics)
    import CoreGraphics
#endif

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct FullScreenTests {
    private let apps = FakeAppControl()
    private let access = FakeWindowAccess()
    private let watcher = FakeAppWatcher()
    private let screens = FakeScreens()
    private let scheduler = FakeScheduler()
    private let kitty = RunningApp(
        pid: 1, bundleID: "net.kovidgoyal.kitty", name: "kitty", isActive: false, isHidden: false, isRegular: true)
    private let finder = RunningApp(
        pid: 2, bundleID: "com.apple.finder", name: "Finder", isActive: false, isHidden: false, isRegular: true)
    private let fullScreenOn: ModuleSettings = ["windows": .table(["full_screen": .boolean(true)])]
    private let fullScreenOff: ModuleSettings = ["windows": .table(["full_screen": .boolean(false)])]

    /// The module, off, on a 1512 by 982 screen, running commands through `runner`.
    private func module(runner: FakeRunner = FakeRunner()) -> WindowManagerModule {
        screens.screen = ScreenRects(
            full: CGRect(x: 0, y: 0, width: 1512, height: 982), visible: CGRect(x: 0, y: 0, width: 1512, height: 957))
        let system = WindowManagerSystem(
            apps: apps, windows: access, watcher: watcher, screens: screens, scheduler: scheduler,
            inspector: WindowInspectorSystem(
                picker: FakeWindowPicker(), panel: FakeInspectorPanel(), clipboard: FakeClipboard()),
            runner: runner)
        return WindowManagerModule(system: system, routes: ModuleRoutes(), log: Log(writer: RecordingLogWriter()))
    }

    /// A new window of the app with process ID `pid`.
    private func window(of pid: Int32) -> FakeAppWindow {
        let window = FakeAppWindow()
        let watched = access.apps[pid] ?? FakeWatchedApp()
        watched.current = (watched.current ?? []) + [window]
        access.apps[pid] = watched
        return window
    }

    /// What `defaults export` gives for Reduce motion set to `isOn`.
    private nonisolated static func exported(reduceMotion isOn: Bool) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>reduceMotion</key>\(isOn ? "<true/>" : "<false/>")</dict></plist>
        """
    }

    @Test func settingReadsOnOffAndLeftOut() {
        let on = WindowManagerConfig.read(["windows": .table(["full_screen": .boolean(true)])]) { _, _ in }
        let off = WindowManagerConfig.read(["windows": .table(["full_screen": .boolean(false)])]) { _, _ in }
        #expect(on.fullScreen == true)
        #expect(off.fullScreen == false)
        #expect(WindowManagerConfig.read([:]) { _, _ in }.fullScreen == nil)
    }

    @Test func fullScreenWindowIsManagedOnlyWhenWindowsGoFullScreen() {
        let facts = WindowFacts(role: "AXWindow", subrole: "AXStandardWindow", title: "Main", isFullScreen: true)
        #expect(WindowLayout.classify(facts, app: nil, floats: []) == .float(.fullScreen))
        #expect(WindowLayout.classify(facts, app: nil, floats: [], fullScreen: true) == .managed)
    }

    @Test func loneWindowGoesFullScreen() async throws {
        let window = window(of: kitty.pid)
        let before = window.frame
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        #expect(window.fullScreenAsks == [true])
        #expect(window.facts.isFullScreen)
        #expect(window.frame == before)
    }

    @Test func windowThatsStillGoingFullScreenIsntAskedAgain() async throws {
        let window = window(of: kitty.pid)
        window.ignoresFullScreen = true
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        await module.resume()
        #expect(window.fullScreenAsks == [true])
    }

    @Test func secondWindowTakesThemOutOfFullScreenAndSharesTheArea() async throws {
        let first = window(of: kitty.pid)
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        let second = window(of: kitty.pid)
        await module.resume()
        #expect(first.fullScreenAsks == [true, false])
        #expect(!first.facts.isFullScreen)
        #expect(second.fullScreenAsks.isEmpty)
        #expect(first.frame == CGRect(x: 0, y: 25, width: 756, height: 957))
        #expect(second.frame == CGRect(x: 756, y: 25, width: 756, height: 957))
    }

    @Test func backToOneWindowGoesFullScreenAgain() async throws {
        let first = window(of: kitty.pid)
        let second = window(of: kitty.pid)
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        #expect(first.fullScreenAsks.isEmpty)
        access.apps[kitty.pid]?.current = [second]
        await module.resume()
        #expect(second.fullScreenAsks == [true])
    }

    @Test func turningItOffTakesTheWindowsOut() async throws {
        let window = window(of: kitty.pid)
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        module.apply(fullScreenOff)
        #expect(window.fullScreenAsks == [true, false])
        #expect(!window.facts.isFullScreen)
    }

    @Test func leftOutLeavesFullScreenAlone() async throws {
        let window = window(of: kitty.pid)
        window.facts.isFullScreen = true
        watcher.apps = [kitty]
        try await module().start()
        #expect(window.fullScreenAsks.isEmpty)
    }

    @Test func fullScreenAppsArentHidden() async throws {
        _ = window(of: finder.pid)
        apps.running = [kitty.bundleID ?? "": kitty, finder.bundleID ?? "": finder]
        watcher.apps = [finder]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        watcher.send(.activated(kitty))
        #expect(apps.calls.isEmpty)
    }

    @Test func onTurnsReduceMotionOnAndRestartsTheDock() async throws {
        let runner = FakeRunner { command in
            command.arguments.contains("export")
                ? CommandResult(status: 0, output: Self.exported(reduceMotion: false)) : CommandResult(status: 0)
        }
        let module = module(runner: runner)
        module.apply(fullScreenOn)
        try await module.start()
        await module.motionChange?.value
        let ran = runner.commands.map(\.arguments)
        #expect(ran.count == 3)
        #expect(ran.dropFirst().first?.prefix(3) == ["write", "com.apple.universalaccess", "reduceMotion"])
        #expect(ran.last == ["Dock"])
    }

    @Test func reduceMotionAlreadyRightChangesNothing() async throws {
        let runner = FakeRunner { _ in CommandResult(status: 0, output: Self.exported(reduceMotion: false)) }
        let module = module(runner: runner)
        module.apply(fullScreenOff)
        try await module.start()
        await module.motionChange?.value
        #expect(runner.commands.count == 1)
    }

    @Test func refusedWriteLeavesTheDockAlone() async throws {
        let runner = FakeRunner { command in
            command.arguments.contains("write")
                ? CommandResult(status: 1, errors: "Could not write domain") : CommandResult(status: 1)
        }
        let module = module(runner: runner)
        module.apply(fullScreenOn)
        try await module.start()
        await module.motionChange?.value
        #expect(runner.commands.count == 2)
    }

    @Test func leftOutLeavesReduceMotionAlone() async throws {
        let runner = FakeRunner()
        let module = module(runner: runner)
        try await module.start()
        #expect(module.motionChange == nil)
        #expect(runner.commands.isEmpty)
    }

    @Test func offTurnsReduceMotionOff() async throws {
        let runner = FakeRunner { command in
            command.arguments.contains("export")
                ? CommandResult(status: 0, output: Self.exported(reduceMotion: true)) : CommandResult(status: 0)
        }
        let module = module(runner: runner)
        module.apply(fullScreenOff)
        try await module.start()
        await module.motionChange?.value
        let write = runner.commands.map(\.arguments).first { $0.contains("write") }
        #expect(write?.last?.contains("<false/>") == true)
        #expect(runner.commands.last?.arguments == ["Dock"])
    }

    @Test func refusedWriteIsTriedAgainWithTheNextSettings() async throws {
        let runner = FakeRunner { _ in CommandResult(status: 1) }
        let module = module(runner: runner)
        module.apply(fullScreenOn)
        try await module.start()
        await module.motionChange?.value
        module.apply(fullScreenOn)
        await module.motionChange?.value
        #expect(runner.commands.count == 4)
    }

    @Test func dockThatDoesntRestartStillCountsAsSet() async throws {
        let runner = FakeRunner { command in
            command.arguments == ["Dock"]
                ? CommandResult(status: 1, errors: "Operation not permitted") : CommandResult(status: 0)
        }
        let module = module(runner: runner)
        module.apply(fullScreenOn)
        try await module.start()
        await module.motionChange?.value
        module.apply(fullScreenOn)
        await module.motionChange?.value
        #expect(runner.commands.count == 3)
    }

    @Test func leftOutAfterOnLeavesTheWindowsInFullScreen() async throws {
        let window = window(of: kitty.pid)
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        module.apply([:])
        #expect(window.fullScreenAsks == [true])
    }

    @Test func floatingAndMinimisedWindowsDontCount() async throws {
        let main = window(of: kitty.pid)
        let dialog = window(of: kitty.pid)
        dialog.facts = WindowFacts(role: "AXWindow", subrole: "AXDialog", title: "Settings")
        let minimised = window(of: kitty.pid)
        minimised.isMinimized = true
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        #expect(main.fullScreenAsks == [true])
        #expect(dialog.fullScreenAsks.isEmpty)
        #expect(minimised.fullScreenAsks.isEmpty)
    }

    @Test func appsOutOfFullScreenAreStillHidden() async throws {
        _ = window(of: finder.pid)
        _ = window(of: finder.pid)
        apps.running = [kitty.bundleID ?? "": kitty, finder.bundleID ?? "": finder]
        watcher.apps = [finder]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        watcher.send(.activated(kitty))
        #expect(apps.calls == ["hide Finder"])
    }

    @Test func fullScreenAppsAreHiddenWhenTheSettingIsOff() async throws {
        let window = window(of: finder.pid)
        window.facts.isFullScreen = true
        apps.running = [kitty.bundleID ?? "": kitty, finder.bundleID ?? "": finder]
        watcher.apps = [finder]
        let module = module()
        try await module.start()
        watcher.send(.activated(kitty))
        #expect(apps.calls == ["hide Finder"])
    }
}

// Windows on Spaces of their own, and what a refused Reduce motion says.
extension FullScreenTests {
    @Test func windowOnItsOwnSpaceStillCountsForASecondOne() async throws {
        let first = window(of: kitty.pid)
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        // macOS lists only the windows on the Space in view, and the first has a Space of its own.
        let second = FakeAppWindow()
        access.apps[kitty.pid]?.current = [second]
        await module.resume()
        #expect(first.fullScreenAsks == [true, false])
        #expect(second.fullScreenAsks.isEmpty)
    }

    @Test func closedFullScreenWindowIsForgotten() async throws {
        let first = window(of: kitty.pid)
        watcher.apps = [kitty]
        let module = module()
        module.apply(fullScreenOn)
        try await module.start()
        first.facts = WindowFacts(role: nil, subrole: nil, title: nil)
        let second = FakeAppWindow()
        access.apps[kitty.pid]?.current = [second]
        await module.resume()
        #expect(first.fullScreenAsks == [true])
        #expect(second.fullScreenAsks == [true])
    }

    @Test func refusedWriteSaysToGiveFullDiskAccess() {
        let refused = Message.couldntSetReduceMotion(isOn: true, "defaults[1:2] Could not write domain x; exiting")
        let other = Message.couldntSetReduceMotion(isOn: true, "something else")
        #expect(refused.description.contains("Full Disk Access"))
        #expect(!other.description.contains("Full Disk Access"))
    }
}

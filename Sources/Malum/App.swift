import AppKit
import MalumCore
import MalumPlatform

/// Runs Malum as the menu bar app, or quits straight away when another app already runs.
@MainActor
func runApp() -> Never {
    let instance = AppInstance(state: state, locks: locks)
    do {
        guard try instance.claim(processID: getpid()) else {
            announce(.alreadyRunning)
            // launchd starts the login agent again after a failure, so a freshly signed app that
            // launchd starts while the old one is still quitting gets another go once it's gone.
            exit(
                LaunchMode.isLoginAgent(environment: ProcessInfo.processInfo.environment) ? EXIT_FAILURE : EXIT_SUCCESS)
        }
    } catch {
        announce(.failed(error))
        exit(EXIT_FAILURE)
    }
    announce(.running)
    updateLoginAgent()
    let launches = LaunchRecord(state: state)
    checkCrashLoop(launches, overrides: OverrideStore(state: state))
    let routes = ModuleRoutes()
    let popup = PopupCenter(popup: PopupPanel())
    let modules = makeModules(routes: routes, popup: popup)
    let config = LiveConfig(
        reloader: ConfigReloader(files: files, paths: paths, schemas: ConfigSchemas.all),
        modules: ModuleSwitch(modules: modules, permissions: PermissionProbe(home: paths.home), routes: routes),
        overrides: OverrideStore(state: state))
    let menu = MenuFeed(modules: modules, config: config, output: OutputPopup(center: popup), routes: routes)
    config.start()
    Task { await startWhenSigned(config: config, menu: menu) }
    let hangup = SignalWatcher(SIGHUP) { config.reload(force: true) }
    let terminate = SignalWatcher(SIGTERM) { stopAndQuit(config) }
    let walk = PermissionWalk(
        check: PermissionProbe(home: paths.home), open: { PrivacySettings.grant($0) }, report: { announce($0) })
    let actions = SignalWatcher(SIGUSR1) { runRequestedActions(routes, walk: walk, config: config) }
    let keyboards = KeyboardChangeWatcher(onEach: { announce(.keyboardChanged($0)) }, onChange: { config.resume() })
    let quit = NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { _ in MainActor.assumeIsolated { forget(launches) } }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    withExtendedLifetime((menu, config, hangup, terminate, actions, keyboards, quit)) { app.run() }
    exit(EXIT_SUCCESS)
}

/// Runs the actions commands such as `malum screenshot` left for the app, and starts `walk` for
/// `malum permissions`.
@MainActor
private func runRequestedActions(_ routes: ModuleRoutes, walk: PermissionWalk, config: LiveConfig) {
    do {
        for action in try ActionRequests(state: state).take() {
            switch action {
            case PermissionWalk.actionName:
                walk.start(waiting: config.waiting)
            default:
                guard !routes.run(actionNamed: action) else { continue }
                announce(.noModuleFor(action))
            }
        }
    } catch {
        announce(.failed(error))
    }
}

/// Builds every module with its macOS parts, routing shortcuts through `routes`, with the
/// launcher and clipboard history in `popup`.
@MainActor
func makeModules(routes: ModuleRoutes, popup: PopupCenter) -> [any Module] {
    let apps = WorkspaceApps()
    let systems = ModuleSystems(
        keyboard: KeyboardSystem(
            remapper: KeyRemapper(runner: runner, state: state), keyCatcher: EventTap(), state: SystemKeyboardState()),
        windows: WindowManagerSystem(
            apps: apps, windows: AccessibilityWindows(), watcher: WorkspaceAppWatcher(), screens: MainScreen(),
            inspector: WindowInspectorSystem(
                picker: ClickPicker(), panel: InspectorWindow(), clipboard: PasteboardClipboard()),
            runner: runner),
        launcher: LauncherSystem(
            files: files, paths: paths, state: state, apps: apps, folders: FolderWatcher(), popup: popup),
        clipboard: ClipboardSystem(files: files, state: state, clipboard: PasteboardClipboard(), popup: popup),
        samba: SambaSystem(shares: SambaVolumes(), network: NetworkWatcher(), runner: runner, files: files) {
            FileTokenStore(files: files, paths: paths, service: Project.sambaService, account: $0.account)
        },
        screenshots: ScreenshotsSystem(
            files: files, paths: paths, capture: ScreenFreezer(), overlay: FullScreenOverlay(),
            clipboard: PasteboardClipboard()))
    return Modules.all(systems, routes: routes, log: systemLog)
}

/// Stops every module, so what they changed system-wide is undone, then quits. The modules stop
/// before AppKit is asked to quit, since AppKit waits for an answer on the main thread they stop on.
@MainActor
func stopAndQuit(_ config: LiveConfig) {
    Task {
        await config.stopModules()
        NSApplication.shared.terminate(nil)
    }
}

/// Lets the modules start once the installed app is signed with Malum's own certificate. A new
/// install is signed in place first, and started again through launchd as the signed app.
@MainActor
private func startWhenSigned(config: LiveConfig, menu: MenuFeed) async {
    let signing = SelfSigning(runner: runner, files: files, paths: paths, certificate: signingCertificate())
    switch await signing.check(executable: executable) {
    case .signed:
        config.allowModules()
        await StartupApps(files: files, paths: paths, apps: WorkspaceApps()).open { announce($0) }
    case .resigned:
        announce(.resigned)
        do {
            try await signing.restart(userID: getuid())
            exit(EXIT_SUCCESS)
        } catch {
            refuse(.warning(error), menu: menu)
        }
    case .notInstalled:
        refuse(.modulesOff(installed: paths.installedBundle), menu: menu)
    case .failed(let error):
        refuse(.warning(error), menu: menu)
    }
}

/// Keeps the modules off because Malum isn't signed, and says why in the log and the menu.
@MainActor
private func refuse(_ problem: Message, menu: MenuFeed) {
    announce(problem)
    menu.signingProblem = problem.text.description
}

/// Writes down this start, and turns safe mode on when Malum keeps starting, as it does when it
/// crashes at every start.
@MainActor
private func checkCrashLoop(_ launches: LaunchRecord, overrides: OverrideStore) {
    do {
        guard try launches.record(at: Int(Date().timeIntervalSince1970)) else { return }
        try overrides.enterSafeMode(.crashLoop)
        announce(.crashLoop)
    } catch {
        announce(.warning(error))
    }
}

/// Forgets the recent starts when the user quits, so quitting and opening again isn't taken for a crash.
@MainActor
private func forget(_ launches: LaunchRecord) {
    do {
        try launches.clear()
    } catch {
        announce(.warning(error))
    }
}

/// Writes the login agent when the installed app starts and the agent is missing or differs.
@MainActor
private func updateLoginAgent() {
    do {
        switch try LoginAgent(files: files, paths: paths).update(executable: executable) {
        case .written:
            announce(.startsAtLogin(through: paths.loginAgent))
        case .unchanged:
            break
        case .notInstalled:
            announce(.notStartingAtLogin(installed: paths.installedExecutable))
        }
    } catch {
        announce(.warning(error))
    }
}

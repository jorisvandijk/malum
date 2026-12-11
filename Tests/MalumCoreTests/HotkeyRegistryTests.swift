import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct HotkeyRegistryTests {
    /// A `keyboard.toml` with a module's action, an app and a cmd shortcut.
    private static let text = """
        [shortcuts]
        "cmd+h" = "hide_all"
        "hyper+f" = "com.apple.finder"
        "hyper+space" = "malum.launcher"
        """

    /// The registry for `text` and the modules in `offers`, with those in `switchedOn` running.
    private func registry(
        _ text: String = text, offers: [String: HotkeyOffer], switchedOn: Set<String>? = nil
    ) throws -> HotkeyRegistry {
        let config = try #require(KeyboardConfig.read(text).config)
        return HotkeyRegistry(
            bindings: config.bindings, offers: offers, switchedOn: switchedOn ?? Set(offers.keys),
            lines: TOMLLines(text))
    }

    /// The shortcut `name` with `modifiers`, which the test knows is a key.
    private func hotkey(_ modifiers: Set<Modifier>, _ name: String) throws -> Hotkey {
        Hotkey(modifiers: modifiers, key: try #require(Key.named(name)))
    }

    /// Every modifier, which the hyper key holds.
    private let hyper = Set(Modifier.allCases)

    /// The offers of a launcher and a window manager that opens apps and hides with cmd+h.
    private func offers() throws -> [String: HotkeyOffer] {
        [
            "launcher": HotkeyOffer(actions: ["launcher"]),
            "window_manager": HotkeyOffer(
                actions: ["hide_all"], fixedKeys: [try hotkey([.cmd], "m"): "minimize"], opensApps: true),
        ]
    }

    @Test func bindingGoesToTheModuleThatOffersItsAction() throws {
        let registry = try registry(offers: offers())
        #expect(
            registry.target(for: try hotkey(hyper, "space"))
                == HotkeyTarget(module: "launcher", action: .module("launcher")))
        #expect(registry.problems.isEmpty)
    }

    @Test func appBindingGoesToTheModuleThatOpensApps() throws {
        let registry = try registry(offers: offers())
        #expect(
            registry.target(for: try hotkey(hyper, "f"))
                == HotkeyTarget(module: "window_manager", action: .app("com.apple.finder")))
    }

    @Test func appKeysListTheShortcutsThatOpenEachApp() throws {
        let registry = try registry(offers: offers())
        #expect(registry.appKeys == ["com.apple.finder": [try hotkey(hyper, "f")]])
    }

    @Test func fixedKeyGoesToItsModule() throws {
        let registry = try registry(offers: offers())
        #expect(
            registry.target(for: try hotkey([.cmd], "m"))
                == HotkeyTarget(module: "window_manager", action: .module("minimize")))
    }

    @Test func keyNothingHasHasNoTarget() throws {
        let registry = try registry(offers: offers())
        #expect(registry.target(for: try hotkey(hyper, "z")) == nil)
    }

    @Test func bindingOnAFixedKeyIsAnErrorAtItsLine() throws {
        let registry = try registry("[shortcuts]\n\"cmd+m\" = \"malum.launcher\"\n", offers: offers())
        #expect(
            registry.problems == [
                ConfigProblem(
                    .error, file: "keyboard.toml", line: 2, "shortcuts.\"cmd+m\": cmd+m is taken by window_manager")
            ])
        #expect(registry.target(for: try hotkey([.cmd], "m"))?.module == "window_manager")
    }

    @Test func actionNoModuleOffersIsAnErrorAtItsLine() throws {
        let registry = try registry("[shortcuts]\n\"hyper+h\" = \"malum.clipboard_history\"\n", offers: offers())
        #expect(
            registry.problems == [
                ConfigProblem(
                    .error, file: "keyboard.toml", line: 2,
                    "shortcuts.\"hyper+h\": no module offers malum.clipboard_history")
            ])
        #expect(registry.target(for: try hotkey(hyper, "h")) == nil)
    }

    @Test func switchedOffModuleWarnsOnceAndGetsNoKeys() throws {
        let text = "[shortcuts]\n\"hyper+l\" = \"malum.launcher\"\n\"hyper+space\" = \"malum.launcher\"\n"
        let registry = try registry(text, offers: offers(), switchedOn: ["window_manager"])
        #expect(
            registry.problems == [
                ConfigProblem(.warn, file: "keyboard.toml", line: 2, "launcher is switched off, so its keys do nothing")
            ])
        #expect(registry.target(for: try hotkey(hyper, "space")) == nil)
    }

    @Test func fixedKeyOfASwitchedOffModuleIsFree() throws {
        let registry = try registry(
            "[shortcuts]\n\"cmd+m\" = \"malum.launcher\"\n", offers: offers(), switchedOn: ["launcher"])
        #expect(registry.target(for: try hotkey([.cmd], "m"))?.module == "launcher")
        #expect(registry.problems.isEmpty)
    }

    @Test func appsWithNoModuleToOpenThemWarnOnce() throws {
        let text = "[shortcuts]\n\"hyper+b\" = \"com.bitwarden.desktop\"\n\"hyper+f\" = \"com.apple.finder\"\n"
        let registry = try registry(text, offers: ["launcher": HotkeyOffer(actions: ["launcher"])])
        #expect(
            registry.problems == [
                ConfigProblem(
                    .warn, file: "keyboard.toml", line: 2,
                    "no module opens apps yet, so the keys bound to apps do nothing")
            ])
        #expect(registry.target(for: try hotkey(hyper, "f")) == nil)
    }

    @Test func actionOfferedTwiceStaysWithTheFirstModule() throws {
        let registry = try registry(
            offers: ["launcher": HotkeyOffer(actions: ["launcher"]), "other": HotkeyOffer(actions: ["launcher"])],
            switchedOn: ["launcher", "other"])
        #expect(
            registry.problems.contains(
                ConfigProblem(
                    .error, file: "keyboard.toml", "launcher and other both claim launcher, so other doesn't get it")))
        #expect(registry.target(for: try hotkey(hyper, "space"))?.module == "launcher")
    }

    @Test func fixedKeyClaimedTwiceStaysWithTheFirstModule() throws {
        let cmdM = try hotkey([.cmd], "m")
        let registry = try registry(
            "",
            offers: [
                "a_module": HotkeyOffer(fixedKeys: [cmdM: "one"]), "b_module": HotkeyOffer(fixedKeys: [cmdM: "two"]),
            ])
        #expect(
            registry.problems
                == [
                    ConfigProblem(
                        .error, file: "keyboard.toml",
                        "a_module and b_module both claim cmd+m, so b_module doesn't get it")
                ])
        #expect(registry.target(for: cmdM) == HotkeyTarget(module: "a_module", action: .module("one")))
    }

    @Test func dragsAreTakenOnlyByASwitchedOnModule() throws {
        let offers = ["window_manager": HotkeyOffer(takesDrags: true), "launcher": HotkeyOffer(actions: ["launcher"])]
        #expect(try registry(offers: offers).takesDrags)
        #expect(try !registry(offers: offers, switchedOn: ["launcher"]).takesDrags)
        #expect(try !registry(offers: ["launcher": HotkeyOffer(actions: ["launcher"])]).takesDrags)
    }
}

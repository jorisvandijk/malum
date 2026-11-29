import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct ConfigModuleFileTests {
    private let path = "/dots/malum.toml"
    private let file = "/dots/launcher.toml"

    private func config() -> Config {
        Config(schemas: [
            "launcher": ConfigSchema(about: "Opens apps.", settings: ["size": Setting(.integer, "How big it is.")])
        ])
    }

    private func load(_ config: inout Config, _ text: String, launcher: String) -> ConfigReport {
        config.load(text, from: path, moduleFiles: ["launcher": .text(path: file, launcher)])
    }

    @Test func settingsComeFromTheModulesFileAndTheSwitchFromConfig() {
        var config = config()
        let report = load(&config, "[launcher]\nenabled = true\n", launcher: "[settings]\nsize = 3\n")
        #expect(
            report == ConfigReport(loaded: path, moduleFiles: [file], changed: ["launcher"], kept: [], problems: []))
        #expect(config.settings == ["launcher": ["size": .integer(3)]])
        #expect(config.enabled == ["launcher"])
    }

    @Test func moduleWithOnlyItsFileIsOff() {
        var config = config()
        _ = load(&config, "", launcher: "[settings]\nsize = 3\n")
        #expect(config.settings == ["launcher": ["size": .integer(3)]])
        #expect(config.enabled.isEmpty)
    }

    @Test func settingsInBothPlacesKeepTheLastGoodOnes() {
        var config = config()
        _ = load(&config, "[launcher]\n", launcher: "[settings]\nsize = 3\n")
        let report = load(&config, "# both\n[launcher]\nsize = 4\n", launcher: "[settings]\nsize = 5\n")
        #expect(
            report.problems == [
                ConfigProblem(
                    .error, line: 2, "launcher has settings here and in launcher.toml: keep them in one of the two")
            ])
        #expect(report.kept == ["launcher"])
        #expect(report.moduleFiles.isEmpty)
        #expect(config.settings == ["launcher": ["size": .integer(3)]])
    }

    @Test func switchInTheModulesFileIsAProblem() {
        var config = config()
        let report = load(&config, "", launcher: "[settings]\nsize = 3\nenabled = true\n")
        #expect(
            report.problems == [
                ConfigProblem(
                    .error, file: "launcher.toml", line: 3,
                    "enabled goes in the [launcher] table of malum.toml, not here")
            ])
        #expect(report.kept == ["launcher"])
        #expect(config.enabled.isEmpty)
    }

    @Test func everyProblemInTheModulesFileIsReportedAtItsLine() {
        var config = config()
        let report = load(&config, "", launcher: "[settings]\n# launcher\nsize = \"big\"\ncolour = 1\n")
        #expect(
            report.messages.map(\.description) == [
                "[info] loaded /dots/malum.toml",
                "[error] launcher.toml line 3: settings.size should be a whole number",
                "[error] launcher.toml line 4: unknown setting settings.colour",
                "[warn] launcher keeps its last good settings",
            ])
    }

    @Test func settingOutsideItsHeadingIsAnErrorAtItsLine() {
        var config = config()
        let report = config.load("", from: path, moduleFiles: ["launcher": .text(path: file, "# old\nsize = 3\n")])
        #expect(report.problems == [ConfigProblem(.error, file: "launcher.toml", line: 2, .outsideSettings("size"))])
        #expect(report.problems.first?.text.description == "size goes under [settings]")
        #expect(report.kept == ["launcher"])
    }

    @Test func syntaxErrorInTheModulesFileKeepsOnlyThatModule() {
        var config = config()
        let report = load(&config, "", launcher: "[settings]\nsize = \n")
        #expect(report.loaded == path)
        #expect(report.kept == ["launcher"])
        #expect(report.problems.first?.file == "launcher.toml")
        #expect(report.problems.first?.line == 2)
    }

    @Test func unreadableModuleFileKeepsTheLastGoodSettings() {
        var config = config()
        _ = load(&config, "", launcher: "[settings]\nsize = 3\n")
        let error = FileSystemError.unreadable(path: file, reason: "no such file")
        let report = config.load("", from: path, moduleFiles: ["launcher": .unreadable(path: file, error)])
        #expect(report.problems == [ConfigProblem(.error, file: "launcher.toml", error.text)])
        #expect(report.kept == ["launcher"])
        #expect(config.settings == ["launcher": ["size": .integer(3)]])
    }

    @Test func removedModuleFileDropsItsSettings() {
        var config = config()
        _ = load(&config, "", launcher: "[settings]\nsize = 3\n")
        let report = config.load("", from: path)
        #expect(report.changed == ["launcher"])
        #expect(config.settings == ["launcher": [:]])
    }

    @Test func moduleThatChecksItsOwnFileGetsItsProblemsAtTheirLines() {
        var config = Config(schemas: ["keyboard": ConfigSchema(about: "Keys.", settings: [:], fileCheck: .keyboard)])
        let file = "/dots/keyboard.toml"
        let keyboard = "[shortcuts]\n\"hyper+f\" = \"finder\"\n\n[remaps]\nenter = \"tab\"\n"
        let report = config.load("", from: path, moduleFiles: ["keyboard": .text(path: file, keyboard)], apps: .sample)
        #expect(report.problems == KeyboardConfig.read(keyboard, apps: .sample).problems)
        #expect(report.problems.map(\.line) == [5])
        #expect(report.kept == ["keyboard"])
    }

    @Test func warningInAFileTheModuleChecksKeepsTheRest() {
        var config = Config(schemas: ["keyboard": ConfigSchema(about: "Keys.", settings: [:], fileCheck: .keyboard)])
        let keyboard = "[shortcuts]\n\"hyper+f\" = \"finder\"\n\"hyper+z\" = \"zed\"\n"
        let file = "/dots/keyboard.toml"
        let report = config.load("", from: path, moduleFiles: ["keyboard": .text(path: file, keyboard)], apps: .sample)
        #expect(report.problems.map(\.level) == [.warn])
        #expect(report.kept.isEmpty)
        #expect(config.moduleSettings["keyboard"]?.apps == .sample)
    }

    @Test func newlyInstalledAppAloneChangesNoModule() {
        var config = Config(schemas: ["keyboard": ConfigSchema(about: "Keys.", settings: [:], fileCheck: .keyboard)])
        let file = "/dots/keyboard.toml"
        let keyboard = "[hyper]\nkey = \"caps_lock\"\n"
        _ = config.load("", from: path, moduleFiles: ["keyboard": .text(path: file, keyboard)], apps: AppNames())
        let report = config.load("", from: path, moduleFiles: ["keyboard": .text(path: file, keyboard)], apps: .sample)
        #expect(report.changed.isEmpty)
        #expect(config.moduleSettings["keyboard"]?.apps.bundleID(of: "kitty") == "net.kovidgoyal.kitty")
    }

    @Test func terminalNoAppHasIsAWarning() {
        var config = Config(schemas: [SystemConfig.id: SystemConfig.schema])
        let report = config.load("[system_config]\nenabled = true\nterminal = \"kity\"\n", from: path, apps: .sample)
        #expect(
            report.problems.map(\.message) == [
                Message(.warn, "malum.toml line 3: system_config.terminal: no app is called kity, did you mean kitty?")
            ])
        #expect(report.kept.isEmpty)
    }

    @Test func switchInAFileTheModuleChecksIsReportedOnce() {
        var config = Config(schemas: ["keyboard": ConfigSchema(about: "Keys.", settings: [:], fileCheck: .keyboard)])
        let file = "/dots/keyboard.toml"
        let report = config.load("", from: path, moduleFiles: ["keyboard": .text(path: file, "enabled = true\n")])
        #expect(
            report.problems == [
                ConfigProblem(
                    .error, file: "keyboard.toml", line: 1,
                    "enabled goes in the [keyboard] table of malum.toml, not here")
            ])
        #expect(report.kept == ["keyboard"])
    }

    @Test func moduleThatChecksItsOwnFileTakesItWhole() {
        var config = Config(schemas: ["keyboard": ConfigSchema(about: "Keys.", settings: [:], fileCheck: .keyboard)])
        let keyboard = "[hyper]\nkey = \"caps_lock\"\n\n[shortcuts]\n\"hyper+f\" = \"finder\"\n"
        let file = "/dots/keyboard.toml"
        let report = config.load("", from: path, moduleFiles: ["keyboard": .text(path: file, keyboard)], apps: .sample)
        #expect(report.problems.isEmpty)
        #expect(config.settings["keyboard"]?["hyper"] == .table(["key": .string("caps_lock")]))
    }

    @Test func moduleFileTextIsHandedOverAsChecked() {
        var config = config()
        _ = load(&config, "[launcher]\nenabled = true\n", launcher: "[settings]\nsize = 3\n")
        #expect(
            config.moduleSettings["launcher"]
                == ModuleSettings(table: ["size": .integer(3)], file: "[settings]\nsize = 3\n"))
    }

    @Test func settingsInConfigHaveNoFileText() {
        var config = config()
        _ = config.load("[launcher]\nsize = 3\n", from: path)
        #expect(config.moduleSettings["launcher"] == ModuleSettings(table: ["size": .integer(3)]))
    }

    @Test func fileChangeThatKeepsTheSettingsStillCountsAsChanged() {
        var config = config()
        _ = load(&config, "", launcher: "[settings]\nsize = 3\n")
        let report = load(&config, "", launcher: "[settings]\n# moved down\nsize = 3\n")
        #expect(report.changed == ["launcher"])
    }
}

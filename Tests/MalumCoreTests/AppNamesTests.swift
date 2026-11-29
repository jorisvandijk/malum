import Testing

@testable import MalumCore

@Suite(.timeLimit(.minutes(1)))
struct AppNamesTests {
    @Test func nameIsTheFileNameInLowercaseWithUnderscores() {
        #expect(AppNames.name(of: "Bitwarden.app") == "bitwarden")
        #expect(AppNames.name(of: "Home Assistant.app") == "home_assistant")
        #expect(AppNames.name(of: "Command-X") == "command_x")
        #expect(AppNames.name(of: "  Weird -- Name 2 .app") == "weird_name_2")
        #expect(AppNames.name(of: "--.app") == nil)
    }

    @Test func onlyNamesWrittenAsNamesAreNames() {
        #expect(AppNames.isName("home_assistant"))
        #expect(AppNames.isName("mpv"))
        #expect(!AppNames.isName("Home_Assistant"))
        #expect(!AppNames.isName("com.apple.finder"))
        #expect(!AppNames.isName("home__assistant"))
        #expect(!AppNames.isName("_mpv"))
        #expect(!AppNames.isName(""))
    }

    @Test func appsAreFoundByName() {
        #expect(AppNames.sample.bundleID(of: "home_assistant") == "io.robbie.HomeAssistant")
        #expect(AppNames.sample.app("safari")?.path == "/Applications/Safari.app")
        #expect(AppNames.sample.bundleID(of: "zed") == nil)
    }

    @Test func partsOfMacOSHaveFixedNamesAndNoPath() {
        #expect(AppNames().bundleID(of: "password_prompts") == "com.apple.SecurityAgent")
        #expect(AppNames().bundleID(of: "open_and_save_dialogs") == "com.apple.appkit.xpc.openAndSavePanelService")
        #expect(AppNames().app("system_alerts")?.path == nil)
    }

    @Test func firstAppKeepsANameTwoMake() {
        let apps = AppNames([
            LaunchableApp(name: "Notes", path: "/System/Applications/Notes.app", bundleID: "com.apple.Notes"),
            LaunchableApp(name: "notes", path: "/Applications/notes.app", bundleID: "com.example.notes"),
            LaunchableApp(name: "Nameless", path: "/Applications/Nameless.app", bundleID: nil),
        ])
        #expect(apps.bundleID(of: "notes") == "com.apple.Notes")
        #expect(apps.bundleID(of: "nameless") == nil)
    }

    @Test func nameIsFoundByBundleID() {
        #expect(AppNames.sample.name(ofBundleID: "com.bitwarden.desktop") == "bitwarden")
        #expect(AppNames.sample.name(ofBundleID: "com.apple.securityagent") == "password_prompts")
        #expect(AppNames.sample.name(ofBundleID: "com.example.none") == nil)
    }

    @Test func nearestNameIsAFewLettersOff() {
        #expect(AppNames.sample.nearest(to: "bitwardn") == "bitwarden")
        #expect(AppNames.sample.nearest(to: "kity") == "kitty")
        #expect(AppNames.sample.nearest(to: "photoshop") == nil)
    }

    @Test func installedAppsAreTheOnesTheLauncherFinds() {
        let mail = AppNames.bundle("Bitwarden", "com.bitwarden.desktop")
        let apps = AppNames.installed(
            files: FakeFileSystem(texts: [mail.path: mail.text]), paths: Paths(home: "/Users/test"))
        #expect(apps.bundleID(of: "bitwarden") == "com.bitwarden.desktop")
        #expect(apps.bundleID(of: "password_prompts") == "com.apple.SecurityAgent")
    }
}

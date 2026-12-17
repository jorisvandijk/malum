import Testing

@testable import MalumCore

/// Zen's app config, with the helpers of `AppConfigsTests`.
extension AppConfigsTests {
    private static let zen = "Library/Application Support/Zen"
    private static let zenPolicies = "/Library/Preferences/app.zen-browser.zen"

    /// What Zen gets from its file: `user.js`, the policies' domains, and the problems.
    private struct ZenRead {
        let userJS: String
        let domains: Set<String>
        let problems: [Message]
    }

    /// The `user.js` and policies' domains `text` asks for, and the problems found in it.
    private func zenRead(_ text: String) throws -> ZenRead {
        let config = try #require(AppConfigs.app(named: "zen"))
        var reader = try TableReader(text, file: "apps/zen.toml")
        let read = config.read(&reader, home: "/Users/test")
        let userJS = read.files.first { $0.path == "\(Self.zen)/Profiles/default/user.js" }?.text ?? ""
        return ZenRead(
            userJS: userJS, domains: Set(read.preferences.map(\.domain)),
            problems: reader.problems.map { Message($0.level, $0.text) })
    }

    @Test func zenWritesItsProfileInItsOwnFolder() throws {
        let (files, problems) = try read("[startup]\nopen = \"last_session\"\n", app: "zen")
        #expect(problems.isEmpty)
        #expect(
            files.map(\.path) == [
                "\(Self.zen)/profiles.ini", "\(Self.zen)/Profiles/default/compatibility.ini",
                "\(Self.zen)/Profiles/default/user.js",
            ])
        #expect(files[1].text.contains("LastPlatformDir=/Applications/Zen.app/Contents/Resources\n"))
        #expect(files[2].text.contains(#"user_pref("browser.startup.page", 3);"#))
    }

    @Test func zenPoliciesGoInItsBundleIDsDomain() throws {
        let read = try zenRead("[extensions]\nublock-origin = \"uBlock0@raymondhill.net\"\n")
        #expect(read.problems.isEmpty)
        #expect(read.domains == [Self.zenPolicies])
    }

    @Test func zenSettingsWriteZensPrefs() throws {
        let read = try zenRead(
            """
            [appearance]
            mode = "system"

            [layout]
            toolbars = "single"

            [compact_mode]
            enabled = true
            show_on_hover = true

            [startup]
            show_splash = false
            """)
        #expect(read.problems.isEmpty)
        for pref in [
            #"user_pref("zen.view.window.scheme", 2);"#,
            #"user_pref("layout.css.prefers-color-scheme.content-override", 2);"#,
            #"user_pref("zen.view.use-single-toolbar", true);"#, #"user_pref("zen.view.sidebar-expanded", true);"#,
            #"user_pref("zen.view.compact.enable-at-startup", true);"#,
            #"user_pref("zen.view.compact.show-sidebar-and-toolbar-on-hover", true);"#,
            #"user_pref("zen.watermark.enabled", false);"#,
        ] {
            #expect(read.userJS.contains(pref))
        }
    }

    @Test func zenCollapsedToolbarNarrowsTheSidebar() throws {
        let read = try zenRead("[layout]\ntoolbars = \"collapsed\"\n[appearance]\nmode = \"dark\"\n")
        #expect(read.problems.isEmpty)
        #expect(read.userJS.contains(#"user_pref("zen.view.use-single-toolbar", false);"#))
        #expect(read.userJS.contains(#"user_pref("zen.view.sidebar-expanded", false);"#))
        #expect(read.userJS.contains(#"user_pref("zen.view.window.scheme", 0);"#))
    }

    @Test func zenTakesNoneOfLibreWolfsOwnSettings() throws {
        let read = try zenRead("[tabs]\nvertical = true\n[sidebar]\ntools = []\n[toolbar]\nbuttons = []\n")
        #expect(read.problems.count == 3)
        #expect(!read.userJS.contains("sidebar."))
        #expect(!read.userJS.contains("browser.uiCustomization.state"))
    }

    @Test func zenLastTabSettingWritesZensOwnSwitchToo() throws {
        let read = try zenRead("[window]\nclose_with_last_tab = false\n")
        #expect(read.problems.isEmpty)
        #expect(read.userJS.contains(#"user_pref("browser.tabs.closeWindowWithLastTab", false);"#))
        #expect(read.userJS.contains(#"user_pref("zen.tabs.close-window-with-empty", false);"#))
    }
}

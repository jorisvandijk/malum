import Testing

@testable import MalumCore

/// The Firefox engine, with a made-up browser, so nothing in it is LibreWolf's.
struct FirefoxBrowserTests {
    private static let browser = FirefoxBrowser(
        name: "testfox", title: "Testfox", app: "Testfox.app", bundleID: "org.example.testfox", folder: "Testfox")
    private static let firefox = FirefoxCatalog(browser)
    private static let config = browser.config(firefox.catalog([firefox.window(), firefox.extensions, firefox.css]))

    /// What `text` makes of the browser: its files and its policies.
    private func read(_ text: String) throws -> AppSettings {
        var reader = try TableReader(text, file: "apps/testfox.toml")
        let settings = Self.config.read(&reader, home: "/Users/test")
        #expect(reader.problems.isEmpty)
        return settings
    }

    @Test func browserFilesGoInItsOwnFolder() throws {
        let files = try read("[window]\nclose_with_last_tab = true\n").files
        let folder = "Library/Application Support/Testfox"
        #expect(
            files.map(\.path) == [
                "\(folder)/profiles.ini", "\(folder)/Profiles/default/compatibility.ini",
                "\(folder)/Profiles/default/user.js",
            ])
        #expect(files[1].text.contains("LastPlatformDir=/Applications/Testfox.app/Contents/Resources\n"))
        #expect(files[2].text.contains(#"user_pref("browser.tabs.closeWindowWithLastTab", true);"#))
    }

    @Test func browserPoliciesGoInItsBundleIDsDomain() throws {
        let preferences = try read("[extensions]\nublock-origin = \"uBlock0@raymondhill.net\"\n").preferences
        #expect(Self.config.policies == "/Library/Preferences/org.example.testfox")
        #expect(Set(preferences.map(\.domain)) == ["/Library/Preferences/org.example.testfox"])
        #expect(preferences.map(\.key).contains("EnterprisePoliciesEnabled"))
    }

    @Test func browserSharedTablesNameTheBrowser() throws {
        let tables = try #require(Self.config.catalog).tables
        #expect(
            tables.map(\.name) == [
                "window", "extensions", "css", "bookmarks", "bookmarks.menu", "bookmarks.toolbar",
                "search_engines", "ublock_origin.filters",
            ])
        #expect(tables.first?.about == "Closing and quitting Testfox.")
        #expect(tables.filter { $0.about.contains("LibreWolf") }.isEmpty)
    }
}

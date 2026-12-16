/// A browser built on Firefox, which Malum sets up the same way whichever it is: its settings go
/// into its profile's `user.js` and `userChrome.css`, and its add-ons, bookmarks and search engines
/// into its policies, which every user of the Mac gets. Browsers differ only in where they live and
/// in the settings their catalogs take.
struct FirefoxBrowser: Sendable {
    /// The name of its file in `apps/`, such as `librewolf`.
    let name: String
    /// The name it goes by, such as `LibreWolf`, which its catalog's text uses.
    let title: String
    /// The app its cask puts in `/Applications`, such as `LibreWolf.app`.
    let app: String
    /// Its bundle ID, such as `net.librewolf.librewolf`, which names the domain of its policies.
    let bundleID: String
    /// Its folder in Application Support, which holds its profiles, such as `LibreWolf`.
    let folder: String

    /// Where the policies of every Firefox browser go, by bundle ID.
    private static let policiesRoot = "/Library/Preferences"
    /// The profile Malum writes to, by its folder in the browser's.
    private static let profile = "Profiles/default"
    /// The function `user.js` calls once per preference.
    private static let userPref = "user_pref"

    /// The domain of its policies, such as `/Library/Preferences/net.librewolf.librewolf`.
    var policies: String { "\(Self.policiesRoot)/\(bundleID)" }

    /// Its app config, read through `catalog`: its list of profiles and the profile's compatibility
    /// file once, so it starts with the profile Malum writes to, and that profile's `user.js` and
    /// `userChrome.css` each time.
    func config(_ catalog: Catalog) -> AppConfig {
        let folder = "\(Paths.applicationSupportRoot)/\(self.folder)"
        return AppConfig(
            name: name,
            policies: policies,
            files: [
                AppConfigFile("\(folder)/profiles.ini", .fixed(profiles), onlyWhenMissing: true),
                AppConfigFile(
                    "\(folder)/\(Self.profile)/compatibility.ini", .fixed(compatibility), onlyWhenMissing: true),
                AppConfigFile(
                    "\(folder)/\(Self.profile)/user.js",
                    .calls(table: FirefoxPolicies.settingsTable, function: Self.userPref)),
                AppConfigFile(
                    "\(folder)/\(Self.profile)/chrome/userChrome.css", .css(table: FirefoxPolicies.cssTable)),
            ],
            catalog: catalog)
    }

    /// Its list of profiles, which makes it start with the one Malum writes to. The browser keeps
    /// the list up to date itself.
    private var profiles: String {
        """
        [General]
        StartWithLastProfile=1

        [Profile0]
        Default=1
        IsRelative=1
        Name=default
        Path=\(Self.profile)

        """
    }

    /// What the browser writes in a profile once it has used it. It only takes a profile that has
    /// this, so the one Malum writes to is used from its first start. It keeps it up to date itself.
    private var compatibility: String {
        let app = "\(Paths.systemApplications)/\(self.app)"
        return """
            [Compatibility]
            LastPlatformDir=\(app)/Contents/Resources
            LastAppDir=\(app)/Contents/Resources/browser

            """
    }
}

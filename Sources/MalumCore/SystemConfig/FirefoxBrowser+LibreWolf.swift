/// LibreWolf: where it lives, the settings only it takes, and its catalog, made of those and the
/// ones every browser built on Firefox shares.
extension FirefoxBrowser {
    /// LibreWolf, as the `librewolf` cask installs it.
    static let libreWolf = FirefoxBrowser(
        name: "librewolf", title: "LibreWolf", app: "LibreWolf.app", bundleID: "net.librewolf.librewolf",
        folder: "LibreWolf")
}

extension AppCatalogs {
    /// The settings every browser built on Firefox shares, for LibreWolf.
    private static let firefox = FirefoxCatalog(.libreWolf)

    /// `apps/librewolf.toml`.
    static let libreWolf = firefox.catalog([
        libreWolfAppearance, firefox.window, firefox.startup, libreWolfPrivacy, firefox.extensions,
        libreWolfTabs, libreWolfSidebar, libreWolfToolbar, firefox.bookmarksToolbar, firefox.addressBar,
        firefox.search, firefox.translations, firefox.navigation, firefox.video, firefox.websites,
        firefox.uBlockOrigin, firefox.css,
    ])

    /// A preference in LibreWolf's `user.js`, by its name in `about:config`.
    private static func libreWolf(_ key: String) -> CatalogSetting.Target {
        FirefoxCatalog.pref(key)
    }

    /// The tools LibreWolf's sidebar can show, by their names and the ids LibreWolf keeps.
    private static let sidebarTools = [
        CatalogValue.Part("chatbot", "aichat"), CatalogValue.Part("synced_tabs", "syncedtabs"),
        CatalogValue.Part("history", "history"), CatalogValue.Part("bookmarks", "bookmarks"),
    ]

    /// The buttons LibreWolf's toolbar takes, by their names and the ids LibreWolf keeps.
    private static let toolbarButtons = [
        ("back", "back-button"), ("forward", "forward-button"), ("reload", "stop-reload-button"),
        ("home", "home-button"), ("space", "spring"), ("address_bar", "urlbar-container"),
        ("downloads", "downloads-button"), ("library", "library-button"), ("sidebar", "sidebar-button"),
        ("bookmarks", "bookmarks-menu-button"), ("history", "history-panelmenu"), ("new_tab", "new-tab-button"),
        ("new_window", "new-window-button"), ("print", "print-button"), ("fullscreen", "fullscreen-button"),
        ("developer", "developer-button"), ("account", "fxa-toolbar-menu-button"),
        ("extensions", "unified-extensions-button"), ("menu", "PanelUI-button"),
    ].map { CatalogValue.Part($0.0, $0.1) }

    /// What fingerprinting protection LibreWolf asks for when sites may still see light or dark
    /// mode: every protection but the one that hides it.
    private static let allButColorScheme = "+AllTargets,-CSSPrefersColorScheme"

    /// LibreWolf's own themes, for light mode, dark mode and following macOS.
    private enum Theme {
        /// The compact light theme.
        static let light = "firefox-compact-light@mozilla.org"
        /// The compact dark theme.
        static let dark = "firefox-compact-dark@mozilla.org"
        /// The theme that follows macOS.
        static let system = "default-theme@mozilla.org"
    }

    // swiftlint:disable no_magic_numbers
    // LibreWolf keeps these choices as numbers; each word names the number it writes.

    /// How LibreWolf looks.
    private static let libreWolfAppearance = CatalogTable(
        name: "appearance", about: "How LibreWolf looks.",
        settings: [
            CatalogSetting(
                "mode",
                "Light, dark, or following macOS, for LibreWolf's own look and for the sites that have both. "
                    + "\(Project.name) sets LibreWolf's compact theme to match.",
                .choice([
                    CatalogChoice("dark", [.set(.integer(0)), .set(.integer(1)), .set(.string(Theme.dark))]),
                    CatalogChoice("light", [.set(.integer(1)), .set(.integer(0)), .set(.string(Theme.light))]),
                    CatalogChoice("system", [.set(.integer(2)), .remove, .set(.string(Theme.system))]),
                ]),
                [
                    libreWolf("layout.css.prefers-color-scheme.content-override"),
                    libreWolf("ui.systemUsesDarkTheme"), libreWolf("extensions.activeThemeID"),
                ]),
            CatalogSetting(
                "nova_design", "Whether LibreWolf uses the Nova redesign of its interface.", .flag,
                [libreWolf("browser.nova.enabled")]),
        ])

    // swiftlint:enable no_magic_numbers

    /// What LibreWolf hides from sites and clears, from its strict defaults.
    private static let libreWolfPrivacy = CatalogTable(
        name: "privacy", about: "What LibreWolf hides from sites and clears.",
        settings: [
            CatalogSetting(
                "fingerprinting",
                "How LibreWolf hides what makes this Mac stand out to sites: \"resist\" is LibreWolf's strict "
                    + "default, which also hides dark mode and the time zone; \"protect\" is every other "
                    + "protection, so sites still see light or dark mode; \"off\" is none.",
                .choice([
                    CatalogChoice("resist", [.set(.boolean(true)), .leave, .leave]),
                    CatalogChoice(
                        "protect", [.set(.boolean(false)), .set(.boolean(true)), .set(.string(allButColorScheme))]),
                    CatalogChoice("off", [.set(.boolean(false)), .set(.boolean(false)), .leave]),
                ]),
                [
                    libreWolf("privacy.resistFingerprinting"), libreWolf("privacy.fingerprintingProtection"),
                    libreWolf("privacy.fingerprintingProtection.overrides"),
                ]),
            CatalogSetting(
                "clear_on_quit",
                "Whether LibreWolf clears cookies, history and the rest when it quits, as it does by default. "
                    + "Off keeps the tabs of last time.",
                .flag, [libreWolf("privacy.sanitize.sanitizeOnShutdown")]),
        ])

    /// Where LibreWolf shows its tabs.
    private static let libreWolfTabs = CatalogTable(
        name: "tabs", about: "Where LibreWolf shows its tabs.",
        settings: [
            CatalogSetting(
                "vertical", "Whether the tabs are in the sidebar, down the side of the window, not along the top.",
                .combinedFlag(on: [.set(.boolean(true)), .set(.boolean(true))], off: [.leave, .set(.boolean(false))]),
                [libreWolf("sidebar.revamp"), libreWolf(FirefoxPolicies.verticalTabs)])
        ])

    /// The tools LibreWolf's sidebar shows.
    private static let libreWolfSidebar = CatalogTable(
        name: "sidebar", about: "The sidebar's tools.",
        settings: [
            CatalogSetting(
                "tools", "The tools the sidebar shows buttons for, in order, or none.",
                .parts(sidebarTools, join: ",", none: "none"), [libreWolf("sidebar.main.tools")])
        ])

    /// LibreWolf's toolbar.
    private static let libreWolfToolbar = CatalogTable(
        name: "toolbar", about: "The toolbar with the address bar.",
        settings: [
            CatalogSetting(
                "buttons",
                "The toolbar's buttons, in order, with \"space\" for room that grows. "
                    + "\(Project.name) puts the add-ons' buttons in the extensions menu.",
                .partList(toolbarButtons), [libreWolf(FirefoxPolicies.toolbarState)])
        ])
}

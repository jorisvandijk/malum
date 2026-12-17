/// Zen: where it lives, the settings only it takes, and its catalog, made of those and the ones
/// every browser built on Firefox shares.
extension FirefoxBrowser {
    /// Zen, as the `zen` cask installs it.
    static let zen = FirefoxBrowser(
        name: "zen", title: "Zen", app: "Zen.app", bundleID: "app.zen-browser.zen", folder: "Zen")
}

extension AppCatalogs {
    /// The settings every browser built on Firefox shares, for Zen.
    private static let firefox = FirefoxCatalog(.zen)

    /// `apps/zen.toml`.
    static let zen = firefox.catalog([
        zenAppearance, zenWindow, firefox.startup([zenSplash]), zenPrivacy, firefox.extensions, zenLayout,
        zenCompactMode, firefox.bookmarksToolbar, firefox.addressBar, firefox.search, firefox.translations,
        firefox.navigation, firefox.video, firefox.websites, firefox.uBlockOrigin, firefox.css,
    ])

    /// A preference in Zen's `user.js`, by its name in `about:config`.
    private static func zen(_ key: String) -> CatalogSetting.Target {
        FirefoxCatalog.pref(key)
    }

    // swiftlint:disable no_magic_numbers
    // Zen keeps these choices as numbers; each word names the number it writes.

    /// How Zen looks.
    private static let zenAppearance = CatalogTable(
        name: "appearance", about: "How Zen looks.",
        settings: [
            CatalogSetting(
                "mode", "Light, dark, or following macOS, for Zen's own look and for the sites that have both.",
                .choice([
                    CatalogChoice("dark", [.set(.integer(0)), .set(.integer(0))]),
                    CatalogChoice("light", [.set(.integer(1)), .set(.integer(1))]),
                    CatalogChoice("system", [.set(.integer(2)), .set(.integer(2))]),
                ]),
                [zen("zen.view.window.scheme"), zen("layout.css.prefers-color-scheme.content-override")])
        ])

    // swiftlint:enable no_magic_numbers

    /// Where Zen puts its toolbar.
    private static let zenLayout = CatalogTable(
        name: "layout", about: "Where Zen puts its toolbar.",
        settings: [
            CatalogSetting(
                "toolbars",
                "\"single\" puts the address bar and the buttons at the top of the sidebar, \"multiple\" gives "
                    + "them a toolbar of their own along the top, and \"collapsed\" does that and narrows the "
                    + "sidebar to icons.",
                .choice([
                    CatalogChoice("single", [.set(.boolean(true)), .set(.boolean(true))]),
                    CatalogChoice("multiple", [.set(.boolean(false)), .set(.boolean(true))]),
                    CatalogChoice("collapsed", [.set(.boolean(false)), .set(.boolean(false))]),
                ]),
                [zen("zen.view.use-single-toolbar"), zen("zen.view.sidebar-expanded")])
        ])

    /// Zen's compact mode, which hides the sidebar until it's needed.
    private static let zenCompactMode = CatalogTable(
        name: "compact_mode", about: "Compact mode, which hides the sidebar until it's needed.",
        settings: [
            CatalogSetting(
                "enabled",
                "Whether Zen starts in compact mode. Zen's own shortcut still turns it on and off while Zen runs.",
                .flag, [zen("zen.view.compact.enable-at-startup")]),
            CatalogSetting(
                "show_on_hover", "Whether pointing at the edge of the window shows the hidden sidebar.", .flag,
                [zen("zen.view.compact.show-sidebar-and-toolbar-on-hover")]),
        ])

    /// Closing and quitting Zen, which has its own switch for closing the window with the last tab.
    private static let zenWindow = firefox.window(lastTab: ["zen.tabs.close-window-with-empty"])

    /// Whether Zen shows its splash screen when it starts.
    private static let zenSplash = CatalogSetting(
        "show_splash", "Whether Zen shows its splash screen for a moment when it starts.", .flag,
        [zen("zen.watermark.enabled")])

    /// What Zen hides from sites and clears, from Firefox's defaults.
    private static let zenPrivacy = firefox.privacy(
        fingerprinting: "How Zen hides what makes this Mac stand out to sites: \"resist\" is the strictest, which "
            + "also hides dark mode and the time zone; \"protect\" is every other protection, so sites still "
            + "see light or dark mode; \"off\" is none.",
        clearOnQuit: "Whether Zen clears cookies, history and the rest when it quits. Off, Zen's default, keeps "
            + "the tabs of last time.")
}

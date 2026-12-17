/// The settings every browser built on Firefox shares, written for one browser, and the catalog a
/// browser gets from them and its own. Each browser's own settings live in its own file, such as
/// `FirefoxBrowser+LibreWolf.swift`, which also lists its tables in the order its page shows them.
struct FirefoxCatalog: Sendable {
    /// The browser the settings are for.
    let browser: FirefoxBrowser

    /// Creates the settings for `browser`.
    init(_ browser: FirefoxBrowser) {
        self.browser = browser
    }

    /// A preference in the profile's `user.js`, by its name in `about:config`.
    static func pref(_ key: String) -> CatalogSetting.Target {
        .file([FirefoxPolicies.settingsTable, key])
    }

    /// A key in the policies, by its path in Mozilla's policy templates.
    private static func policy(_ path: String...) -> CatalogSetting.Target {
        .file([AppConfig.policiesTable] + path)
    }

    /// What fingerprinting protection the browser asks for when sites may still see light or dark
    /// mode: every protection but the one that hides it.
    private static let allButColorScheme = "+AllTargets,-CSSPrefersColorScheme"

    /// The languages Firefox's translations know, by their names and the codes Firefox keeps.
    private static let languages = [
        ("arabic", "ar"), ("bulgarian", "bg"), ("catalan", "ca"), ("chinese", "zh"), ("croatian", "hr"),
        ("czech", "cs"), ("danish", "da"), ("dutch", "nl"), ("english", "en"), ("estonian", "et"),
        ("finnish", "fi"), ("french", "fr"), ("german", "de"), ("greek", "el"), ("hindi", "hi"),
        ("hungarian", "hu"), ("indonesian", "id"), ("italian", "it"), ("japanese", "ja"), ("korean", "ko"),
        ("latvian", "lv"), ("lithuanian", "lt"), ("persian", "fa"), ("polish", "pl"), ("portuguese", "pt"),
        ("romanian", "ro"), ("russian", "ru"), ("serbian", "sr"), ("slovak", "sk"), ("slovenian", "sl"),
        ("spanish", "es"), ("swedish", "sv"), ("turkish", "tr"), ("ukrainian", "uk"), ("vietnamese", "vi"),
    ].map { CatalogValue.Part($0.0, $0.1) }

    /// The browser's catalog, read from `apps/<name>.toml`: `tables` in order, then the shared data
    /// tables. Malum always lets the add-ons in the policies run, which the browser may otherwise
    /// turn off, turns on `userChrome.css`, and never shows the bar that explains find as you type.
    /// It turns on the policies themselves when there are any.
    func catalog(_ tables: [CatalogTable]) -> Catalog {
        Catalog(
            file: Paths.appFile(named: browser.name),
            tables: tables + data,
            always: [
                Catalog.Always(target: Self.pref("extensions.autoDisableScopes"), value: .integer(0)),
                Catalog.Always(
                    target: Self.pref("toolkit.legacyUserProfileCustomizations.stylesheets"), value: .boolean(true)),
                Catalog.Always(target: Self.pref("accessibility.typeaheadfind.flashBar"), value: .integer(0)),
            ],
            arrange: FirefoxPolicies.arrange)
    }

    // swiftlint:disable no_magic_numbers
    // Firefox keeps these choices as numbers; each word names the number it writes.

    /// Closing and quitting the browser.
    /// `lastTab` names the browser's own preferences that also decide whether closing the last tab
    /// closes its window, which the setting writes as well.
    func window(lastTab: [String] = []) -> CatalogTable {
        let lastTabPrefs = ["browser.tabs.closeWindowWithLastTab"] + lastTab
        return CatalogTable(
            name: "window", about: "Closing and quitting \(browser.title).",
            settings: [
                CatalogSetting(
                    "close_with_last_tab", "Whether closing the last tab closes its window.",
                    .combinedFlag(
                        on: lastTabPrefs.map { _ in .set(.boolean(true)) },
                        off: lastTabPrefs.map { _ in .set(.boolean(false)) }),
                    lastTabPrefs.map(Self.pref)),
                CatalogSetting(
                    "quit_shortcut",
                    "What cmd+q does: quits at once, asks first, or nothing.",
                    .choice([
                        CatalogChoice("quit", [.set(.boolean(false)), .set(.boolean(false))]),
                        CatalogChoice("ask", [.set(.boolean(true)), .set(.boolean(false))]),
                        CatalogChoice("off", [.leave, .set(.boolean(true))]),
                    ]), [Self.pref("browser.warnOnQuitShortcut"), Self.pref("browser.quitShortcut.disabled")]),
            ])
    }

    /// What the browser opens when it starts, then `own`, the startup settings only it takes.
    func startup(_ own: [CatalogSetting] = []) -> CatalogTable {
        CatalogTable(
            name: "startup", about: "What \(browser.title) opens when it starts.",
            settings: [
                CatalogSetting(
                    "open", "The tabs of last time, the home page, or a blank page.",
                    .choice([
                        .word("last_session", .integer(3)), .word("home_page", .integer(1)),
                        .word("blank_page", .integer(0)),
                    ]), [Self.pref("browser.startup.page")])
            ] + own)
    }

    /// What the browser hides from sites and clears. Browsers start from different defaults, so
    /// each describes its own: `fingerprinting` and `clearOnQuit` are the two settings' texts.
    func privacy(fingerprinting: String, clearOnQuit: String) -> CatalogTable {
        CatalogTable(
            name: "privacy", about: "What \(browser.title) hides from sites and clears.",
            settings: [
                CatalogSetting(
                    "fingerprinting", fingerprinting,
                    .choice([
                        CatalogChoice("resist", [.set(.boolean(true)), .leave, .leave]),
                        CatalogChoice(
                            "protect",
                            [.set(.boolean(false)), .set(.boolean(true)), .set(.string(Self.allButColorScheme))]),
                        CatalogChoice("off", [.set(.boolean(false)), .set(.boolean(false)), .leave]),
                    ]),
                    [
                        Self.pref("privacy.resistFingerprinting"), Self.pref("privacy.fingerprintingProtection"),
                        Self.pref("privacy.fingerprintingProtection.overrides"),
                    ]),
                CatalogSetting(
                    "clear_on_quit", clearOnQuit, .flag, [Self.pref("privacy.sanitize.sanitizeOnShutdown")]),
            ])
    }

    /// The add-ons the browser installs from addons.mozilla.org.
    var extensions: CatalogTable {
        CatalogTable(
            name: "extensions", about: "The add-ons \(browser.title) installs and keeps, from addons.mozilla.org.",
            data: CatalogData(
                keys: "the add-on's name in its addons.mozilla.org address, such as ublock-origin",
                values: "the add-on's ID, which about:support lists, such as \"uBlock0@raymondhill.net\"",
                into: [AppConfig.policiesTable, FirefoxPolicies.extensionSettings]))
    }

    /// When the bookmarks toolbar shows.
    var bookmarksToolbar: CatalogTable {
        CatalogTable(
            name: "bookmarks_toolbar", about: "The toolbar of bookmarks under the address bar.",
            settings: [
                CatalogSetting(
                    "show", "When it shows: never, always, or only on a new tab.",
                    .choice([
                        .word("never", .string("never")), .word("always", .string("always")),
                        .word("on_new_tab", .string("newtab")),
                    ]), [Self.pref("browser.toolbars.bookmarks.visibility")])
            ])
    }

    /// What shows under the address bar while you type.
    var addressBar: CatalogTable {
        CatalogTable(
            name: "address_bar", about: "The buttons and suggestions under the address bar while you type.",
            settings: [
                CatalogSetting(
                    "show_tabs_button", "Whether there's a button to search the open tabs.", .flag,
                    [Self.pref("browser.urlbar.shortcuts.tabs")]),
                CatalogSetting(
                    "show_actions_button", "Whether there's a button to search \(browser.title)'s actions.", .flag,
                    [Self.pref("browser.urlbar.shortcuts.actions")]),
                CatalogSetting(
                    "suggest_search_engines", "Whether it suggests searching with another engine.", .flag,
                    [Self.pref("browser.urlbar.suggest.engines")]),
                CatalogSetting(
                    "suggest_quick_actions", "Whether it suggests actions, such as clearing history.", .flag,
                    [Self.pref("browser.urlbar.suggest.quickactions")]),
                CatalogSetting(
                    "suggest_top_sites", "Whether it suggests the sites you visit most.", .flag,
                    [Self.pref("browser.urlbar.suggest.topsites")]),
            ])
    }

    /// The address bar's search engine.
    var search: CatalogTable {
        CatalogTable(
            name: "search", about: "Which search engine the address bar uses.",
            settings: [
                CatalogSetting(
                    "default_engine",
                    "The search engine's name, one of [search_engines] or one \(browser.title) has, "
                        + "such as \"DuckDuckGo\".",
                    .text(.plain), [Self.policy(FirefoxPolicies.searchEngines, "Default")])
            ])
    }

    /// The languages the browser offers to translate.
    var translations: CatalogTable {
        CatalogTable(
            name: "translations", about: "Which languages \(browser.title) offers to translate.",
            settings: [
                CatalogSetting(
                    "never_translate", "The languages \(browser.title) never offers to translate a page from.",
                    .parts(Self.languages, join: ","), [Self.pref("browser.translations.neverTranslateLanguages")])
            ])
    }

    /// What the keys that move around a page do.
    var navigation: CatalogTable {
        CatalogTable(
            name: "navigation", about: "What the keys that move around a page do.",
            settings: [
                CatalogSetting(
                    "backspace", "What backspace does outside a text field: goes back, scrolls up a page, or nothing.",
                    .choice([
                        .word("back", .integer(0)), .word("page_up", .integer(1)), .word("nothing", .integer(2)),
                    ]), [Self.pref("browser.backspace_action")])
            ])
    }

    // swiftlint:enable no_magic_numbers

    /// Video on pages.
    var video: CatalogTable {
        CatalogTable(
            name: "video", about: "Video on pages.",
            settings: [
                CatalogSetting(
                    "picture_in_picture",
                    "Whether a video can play in a small window of its own, and shows the button for it.", .flag,
                    [
                        Self.pref("media.videocontrols.picture-in-picture.enabled"),
                        Self.pref("media.videocontrols.picture-in-picture.video-toggle.enabled"),
                    ])
            ])
    }

    /// What sites may use.
    var websites: CatalogTable {
        CatalogTable(
            name: "websites", about: "What sites may use.",
            settings: [
                CatalogSetting(
                    "serial_ports", "Whether a site may ask to use a serial port, such as a tool that flashes a board.",
                    .flag, [Self.pref("dom.webserial.enabled")])
            ])
    }

    /// uBlock Origin's settings.
    var uBlockOrigin: CatalogTable {
        CatalogTable(
            name: "ublock_origin", about: "uBlock Origin's settings.",
            settings: [
                CatalogSetting(
                    "trust_my_filters",
                    "Whether the filters in [ublock_origin.filters] may use what uBlock Origin allows only trusted "
                        + "filters, such as scriptlets.",
                    .flagAs(on: FirefoxPolicies.trustedFilters(true), off: FirefoxPolicies.trustedFilters(false)),
                    [.file(FirefoxPolicies.uBlockOrigin + ["userSettings"])])
            ])
    }

    /// CSS for the browser's own interface.
    var css: CatalogTable {
        CatalogTable(
            name: "css", about: "CSS that changes \(browser.title)'s own interface, such as hiding a button.",
            settings: [
                CatalogSetting(
                    "text", "The CSS, as it is.", .text(.plain),
                    [.file([FirefoxPolicies.cssTable, LineBlock.textKey])])
            ])
    }

    /// The data tables every browser has: bookmarks, search engines and uBlock Origin's filters.
    private var data: [CatalogTable] {
        [
            CatalogTable(name: "bookmarks", about: "\(browser.title)'s bookmarks, in the parts below.", settings: []),
            CatalogTable(
                name: "bookmarks.menu", about: "The bookmarks in the Bookmarks menu, by title.",
                data: CatalogData(
                    keys: "a bookmark's title", values: "its address",
                    into: [AppConfig.policiesTable, FirefoxPolicies.bookmarks, FirefoxPolicies.Placement.menu])),
            CatalogTable(
                name: "bookmarks.toolbar", about: "The bookmarks on the bookmarks toolbar, by title.",
                data: CatalogData(
                    keys: "a bookmark's title", values: "its address",
                    into: [AppConfig.policiesTable, FirefoxPolicies.bookmarks, FirefoxPolicies.Placement.toolbar])),
            CatalogTable(
                name: "search_engines", about: "Search engines \(browser.title) adds to its own, by name.",
                data: CatalogData(
                    keys: "the engine's name",
                    values: "its search address with %s for what you search, or a table of that address and a "
                        + "keyword that searches with it from the address bar, such as "
                        + "{ address = \"https://www.startpage.com/search?q=%s\", keyword = \"@sp\" }. "
                        + "\(Project.name) takes the icon from the site's favicon.ico",
                    into: [AppConfig.policiesTable, FirefoxPolicies.searchEngines, FirefoxPolicies.addedEngines])),
            CatalogTable(
                name: "ublock_origin.filters", about: "uBlock Origin's own filters, by what they're for.",
                data: CatalogData(
                    keys: "what the filters are for, which uBlock Origin shows as a comment above them",
                    values: "a filter in uBlock Origin's syntax, or a list of them, such as "
                        + "\"www.youtube.com##ytd-merch-shelf-renderer\"",
                    into: FirefoxPolicies.uBlockOrigin + ["toOverwrite", "filters"])),
        ]
    }
}

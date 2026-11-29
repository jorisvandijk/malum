/// The apps on this Mac by the names dots uses for them, such as `bitwarden` for
/// `com.bitwarden.desktop`: an app's file name in lowercase, with words joined by `_`, so
/// `Home Assistant.app` is `home_assistant`. A few parts of macOS that have no app file of their
/// own, such as password prompts, have a fixed name.
public struct AppNames: Equatable, Sendable {
    /// An app dots can name.
    struct App: Equatable, Sendable {
        /// Its bundle ID.
        let bundleID: String
        /// Where it is, or nil for a part of macOS without an app file.
        let path: String?
    }

    /// What joins the words of a name.
    private static let joiner: Character = "_"
    /// The end of an app bundle's name.
    private static let appExtension = ".app"
    /// The most edits a name may be from one that's meant, for the "did you mean" in a problem.
    private static let maxSuggestionEdits = 2

    /// The parts of macOS that have no app file in the folders the launcher scans, by their fixed
    /// names.
    private static let system: [String: String] = [
        "password_prompts": "com.apple.SecurityAgent",
        "open_and_save_dialogs": "com.apple.appkit.xpc.openAndSavePanelService",
        "system_alerts": "com.apple.coreservices.uiagent",
        "archive_utility": "com.apple.archiveutility",
    ]

    /// Every app, by name.
    private let apps: [String: App]

    /// The names of `found`, the apps the launcher's index finds, and of the parts of macOS with a
    /// fixed name. An app without a bundle ID can't be named. Of two apps that make the same name,
    /// the first keeps it.
    public init(_ found: [LaunchableApp] = []) {
        var apps = Self.system.mapValues { App(bundleID: $0, path: nil) }
        for app in found {
            guard let bundleID = app.bundleID, let name = Self.name(of: app.name), apps[name] == nil else { continue }
            apps[name] = App(bundleID: bundleID, path: app.path)
        }
        self.apps = apps
    }

    /// The apps installed now, in the folders the launcher scans on `files`.
    public static func installed(files: any FileSystem, paths: Paths) -> Self {
        Self(AppIndex(files: files).apps(in: AppFolder.standard(paths: paths)))
    }

    /// The name of the app whose file is called `file`, with or without `.app`, such as
    /// `home_assistant` for `Home Assistant.app`, or nil when it has no letters or digits. Every
    /// run of other characters becomes one `_`.
    static func name(of file: String) -> String? {
        let shown = file.hasSuffix(appExtension) ? String(file.dropLast(appExtension.count)) : file
        let words = shown.lowercased().split { !$0.isLetter && !$0.isNumber }
        guard !words.isEmpty else { return nil }
        return words.joined(separator: String(joiner))
    }

    /// Whether `text` is written as a name: lowercase letters and digits, in words joined by one `_`.
    static func isName(_ text: String) -> Bool {
        name(of: text) == text
    }

    /// The app called `name`, or nil when there's none.
    func app(_ name: String) -> App? {
        apps[name]
    }

    /// The bundle ID of the app called `name`, or nil when there's none.
    public func bundleID(of name: String) -> String? {
        apps[name]?.bundleID
    }

    /// The name of the app with `bundleID`, or nil when no named app has it.
    public func name(ofBundleID bundleID: String) -> String? {
        apps.filter { $0.value.bundleID.lowercased() == bundleID.lowercased() }.keys.min()
    }

    /// The name nearest to `name`, a name no app has, for a "did you mean", or nil when none is
    /// close.
    func nearest(to name: String) -> String? {
        let scored = apps.keys.map { (name: $0, edits: Self.edits(from: name, to: $0)) }
        let near = scored.filter { $0.edits <= Self.maxSuggestionEdits }
        return near.min { ($0.edits, $0.name) < ($1.edits, $1.name) }?.name
    }

    /// How many letters have to be added, removed or changed to turn `from` into `to`.
    private static func edits(from: String, to: String) -> Int {
        let target = Array(to)
        var previous = Array(0...target.count)
        for (index, letter) in from.enumerated() {
            var current = [index + 1]
            for (column, other) in target.enumerated() {
                let changed = previous[column] + (letter == other ? 0 : 1)
                current.append(min(changed, previous[column + 1] + 1, current[column] + 1))
            }
            previous = current
        }
        return previous.last ?? 0
    }
}

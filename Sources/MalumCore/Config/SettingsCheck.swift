/// What a module checks in its settings on top of their kinds, such as a value from a fixed set or
/// the tables in a list. It runs in both places the settings can be: the module's table in
/// `malum.toml` and its own file.
public enum SettingsCheck: Equatable, Sendable {
    /// The Samba servers, read by `SambaConfig`.
    case samba
    /// The screenshots folder and quick colors, read by `ScreenshotsConfig`.
    case screenshots
    /// The terminal app, looked up by name.
    case systemConfig

    /// Adds what's wrong with `table`, found at `path`, to `reader`, with an app's name looked up in
    /// `apps`.
    func check(_ table: ConfigTable, at path: [String], apps: AppNames, in reader: inout TableReader) {
        let report: ([String], (String) -> MessageText) -> Void = { key, text in
            reader.add(.error, at: path + key, text(TableReader.dotted(path + key)))
        }
        switch self {
        case .samba:
            _ = SambaConfig.read(table, report: report)
        case .screenshots:
            _ = ScreenshotsConfig.read(table, report: report)
        case .systemConfig:
            // A terminal no app is called gets a warning; Run and Show log then use the popup.
            guard case .string(let name)? = table[TerminalLaunch.key] else { return }
            _ = reader.bundleID(of: name, at: path + [TerminalLaunch.key], in: apps)
        }
    }
}

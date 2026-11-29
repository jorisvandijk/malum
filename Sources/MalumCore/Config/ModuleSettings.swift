/// One module's checked settings: its table, and the text of its own file in dots when the settings
/// are there, such as `keyboard.toml`, so the module can find lines without reading the file again.
public struct ModuleSettings: Sendable {
    /// The settings, without `enabled`.
    public let table: ConfigTable
    /// The text of the module's own file as it was checked, or nil when the settings are in `malum.toml`.
    public let file: String?
    /// The apps installed when the settings were checked, which the names in them were looked up in.
    public let apps: AppNames

    /// Creates settings from `table` and the checked text of the module's own `file`, whose app
    /// names were looked up in `apps`.
    public init(table: ConfigTable = [:], file: String? = nil, apps: AppNames = AppNames()) {
        self.table = table
        self.file = file
        self.apps = apps
    }
}

// MARK: - Equatable

extension ModuleSettings: Equatable {
    /// Settings are the same when their table and file are: a newly installed app alone doesn't
    /// change them, so a reload doesn't restart every module. Reload in the menu hands every module
    /// its settings again, with the apps installed then.
    public static func == (lhs: ModuleSettings, rhs: ModuleSettings) -> Bool {
        lhs.table == rhs.table && lhs.file == rhs.file
    }
}

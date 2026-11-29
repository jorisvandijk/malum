/// Apps in dots are written by name, such as `bitwarden`; the settings write what macOS knows them by.
extension CatalogValue {
    /// `given`, the value at `path` of a setting of this kind, with each app's name turned into its
    /// bundle ID, or its path for the Dock, from `apps`. Nil, with the problem added to `reader`,
    /// when the one app it names is unknown or a name isn't written as one. A list keeps the apps
    /// that are known, with a warning for each one that isn't. A value of any other kind, or one
    /// that isn't text, is left as it is, for the setting to check.
    func namingApps(_ given: ConfigValue, at path: [String], _ reader: inout TableReader, apps: AppNames)
        -> ConfigValue?
    {
        switch (self, given) {
        case (.app, .string(let name)):
            return reader.bundleID(of: name, at: path, in: apps).map(ConfigValue.string)
        case (.list(.apps), .array(let items)):
            return known(items, at: path, &reader) { $1.bundleID(of: $0, at: path, in: apps) }
        case (.list(.dockApps), .array(let items)):
            return known(items, at: path, &reader) { $1.path(of: $0, at: path, in: apps) }
        default:
            return given
        }
    }

    /// What `find` gives for each name in `items`, the list at `path`, without the ones it finds
    /// nothing for, or nil and an error when one isn't written as a name. An item that isn't text
    /// is kept, so the setting reports it.
    private func known(
        _ items: [ConfigValue], at path: [String], _ reader: inout TableReader,
        _ find: (String, inout TableReader) -> String?
    ) -> ConfigValue? {
        var known: [ConfigValue] = []
        for item in items {
            guard case .string(let name) = item else {
                known.append(item)
                continue
            }
            guard AppNames.isName(name) else {
                reader.expect(path, self)
                return nil
            }
            if let found = find(name, &reader) { known.append(.string(found)) }
        }
        return .array(known)
    }
}

/// What a shortcut in `keyboard.toml` does: open an app through the module that handles apps, or
/// run an action a module offers.
public enum KeyAction: Equatable, Sendable {
    /// The app with this bundle ID, such as `com.apple.finder`.
    case app(String)
    /// The action a module offers by this name, such as `launcher`, written `malum.launcher`.
    case module(String)

    /// What starts every Malum action written in a config file, such as `malum.launcher`.
    static let prefix = Project.command + "."

    /// What every bundle ID holds and no bare action does.
    private static let bundleIDMark: Character = "."

    /// The action written as `text`: a module's action when it starts with `malum.`, a bundle ID
    /// when it holds another dot, a module's action written the old bare way when it holds none, or
    /// nil when it's empty or nothing follows `malum.`.
    init?(_ text: String) {
        guard !text.hasPrefix(Self.prefix) else {
            let name = String(text.dropFirst(Self.prefix.count))
            guard !name.isEmpty else { return nil }
            self = .module(name)
            return
        }
        guard !text.isEmpty else { return nil }
        self = text.contains(Self.bundleIDMark) ? .app(text) : .module(text)
    }

    /// Whether `text` is a module's action written without `malum.`, which is deprecated.
    static func isBare(_ text: String) -> Bool {
        !text.isEmpty && !text.hasPrefix(prefix) && !text.contains(bundleIDMark)
    }

    /// How `name`, a module's action, is written in a config file, such as `malum.launcher`.
    static func written(_ name: String) -> String { prefix + name }
}

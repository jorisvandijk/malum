/// What a shortcut in `keyboard.toml` does: open an app through the module that handles apps, or
/// run an action a module offers.
public enum KeyAction: Equatable, Sendable {
    /// The app with this bundle ID, such as `com.apple.finder`. A config file names it, such as
    /// `finder`, and `AppNames` gives its bundle ID.
    case app(String)
    /// The action a module offers by this name, such as `launcher`, written `malum.launcher`.
    case module(String)

    /// What starts every Malum action written in a config file, such as `malum.launcher`.
    static let prefix = Project.command + "."

    /// The action written as `text`: a module's action when it starts with `malum.`, otherwise the
    /// app with that name, still to be looked up, or nil when it's empty or nothing follows
    /// `malum.`.
    init?(_ text: String) {
        guard !text.hasPrefix(Self.prefix) else {
            let name = String(text.dropFirst(Self.prefix.count))
            guard !name.isEmpty else { return nil }
            self = .module(name)
            return
        }
        guard !text.isEmpty else { return nil }
        self = .app(text)
    }

    /// How `name`, a module's action, is written in a config file, such as `malum.launcher`.
    static func written(_ name: String) -> String { prefix + name }
}

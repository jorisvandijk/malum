/// The order apps came to the front in, most recent first, as the app switcher keeps it, so a quick
/// hyper+tab can switch back without it.
///
/// Apps go by process ID. It does no I/O: the platform tells it which app came to the front and
/// which quit.
public struct AppOrder: Sendable {
    /// The process IDs, most recent first. Each one is in it at most once.
    private var pids: [Int32] = []

    /// Nothing in front yet.
    public init() {}

    /// The app with `pid` came to the front.
    public mutating func activated(_ pid: Int32) {
        quit(pid)
        pids.insert(pid, at: 0)
    }

    /// The app with `pid` quit, so it's never switched back to.
    public mutating func quit(_ pid: Int32) {
        pids.removeAll { $0 == pid }
    }

    /// The app that was in front most recently other than `front`, the app in front now, or nil
    /// when there's none.
    public func previous(before front: Int32?) -> Int32? {
        pids.first { $0 != front }
    }
}

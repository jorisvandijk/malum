/// Why an app's windows couldn't be read.
enum WindowsUnread: Equatable {
    /// The app is hidden, and its windows can say the wrong kind while it is; nobody sees them anyway.
    case hidden
    /// The app didn't give its window list through Accessibility.
    case unlisted
}

extension AppTracker {
    /// The app's windows, or nil while it's hidden or doesn't list them. Each change in why they
    /// can't be read is logged once, so an app that stays out of the window manager shows why.
    func readableWindows() -> [any AppWindow]? {
        let listed = watched.isHidden ? nil : watched.windows()
        let reason: WindowsUnread? = listed != nil ? nil : watched.isHidden ? .hidden : .unlisted
        if reason != unread {
            unread = reason
            if let reason {
                log.report(.windowsUnread(of: app.name, reason))
            }
        }
        return listed
    }
}

import AppKit
import MalumCore

/// Switches back to the app that was in front before the front one, for a quick hyper+tab, without
/// the app switcher.
///
/// It follows the workspace's activations from the moment it's made, keeping only ordinary apps, the
/// ones the app switcher shows. It brings an app forward the way run or raise does, through
/// `WorkspaceApps`, so it never depends on macOS taking a posted cmd+tab.
@MainActor
final class SwitchBack {
    /// The order apps came to the front in.
    private var order = AppOrder()
    /// Brings apps forward.
    private let apps = WorkspaceApps()
    /// The workspace observers. They live as long as Malum does.
    private var observers: [any NSObjectProtocol] = []

    /// Starts following the workspace, with the app in front now as the first.
    init() {
        if let front = NSWorkspace.shared.frontmostApplication, front.activationPolicy == .regular {
            order.activated(front.processIdentifier)
        }
        let center = NSWorkspace.shared.notificationCenter
        let activated = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let app = Self.app(in: notification), app.activationPolicy == .regular else { return }
            let pid = app.processIdentifier
            MainActor.assumeIsolated { self?.order.activated(pid) }
        }
        let terminated = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let pid = Self.app(in: notification)?.processIdentifier else { return }
            MainActor.assumeIsolated { self?.order.quit(pid) }
        }
        observers = [activated, terminated]
    }

    /// Brings the app that was in front before the front one back to the front, showing it first
    /// when it's hidden. Does nothing when no other app came to the front since Malum started.
    func switchBack() {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        while let pid = order.previous(before: front) {
            guard let process = NSRunningApplication(processIdentifier: pid), !process.isTerminated else {
                order.quit(pid)
                continue
            }
            let app = WorkspaceApps.describe(process)
            if app.isHidden {
                apps.unhide(app)
            }
            apps.activate(app)
            return
        }
    }

    /// The app a workspace notification names, or nil when it names none.
    private nonisolated static func app(in notification: Notification) -> NSRunningApplication? {
        notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    }
}

import AppKit
import MalumCore

/// Brings the app that was in front before the front one forward after a quick hyper+tab, next to
/// the app switcher, since macOS sometimes ignores the cmd+tab Malum posts. When the switcher did
/// its job, that app is in front already and nothing changes.
///
/// It follows the workspace's activations from the moment it's made, keeping only ordinary apps, the
/// ones the app switcher shows. It brings an app forward the way run or raise does, through
/// `WorkspaceApps`.
@MainActor
final class SwitchBack {
    /// The order apps came to the front in.
    private var order = AppOrder()
    /// Brings apps forward.
    private let apps = WorkspaceApps()
    /// The workspace observers. They live as long as Malum does.
    private var observers: [any NSObjectProtocol] = []
    /// The app `remember` noted, which `switchBack` brings forward.
    private var target: Int32?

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

    /// Notes the app that was in front before the front one, as the app switcher opens and before
    /// it changes anything. Nil when no other app came to the front since Malum started.
    func remember() {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        target = nil
        while let pid = order.previous(before: front) {
            guard let process = NSRunningApplication(processIdentifier: pid), !process.isTerminated else {
                order.quit(pid)
                continue
            }
            target = process.processIdentifier
            return
        }
    }

    /// Brings the app `remember` noted to the front, showing it first when it's hidden. Does nothing
    /// when it's in front already or has quit.
    func switchBack() {
        defer { target = nil }
        guard
            let target, let process = NSRunningApplication(processIdentifier: target), !process.isTerminated,
            !process.isActive
        else { return }
        let app = WorkspaceApps.describe(process)
        if app.isHidden {
            apps.unhide(app)
        }
        apps.activate(app)
    }

    /// The app a workspace notification names, or nil when it names none.
    private nonisolated static func app(in notification: Notification) -> NSRunningApplication? {
        notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    }
}

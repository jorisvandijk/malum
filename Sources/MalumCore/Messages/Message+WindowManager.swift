import Foundation

// Linux's Foundation has the geometry types; on macOS they come from CoreGraphics.
#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// The window manager's words.
extension Message {
    /// Hiding the other apps left `apps` in view.
    static func couldntHide(_ apps: [String]) -> Message {
        couldnt("hide \(apps.joined(separator: ", "))", "macOS didn't hide them", level: .warn)
    }

    /// The window titled `title` of `app` is now `kind`.
    static func window(_ title: String?, of app: String, is kind: WindowKind) -> Message {
        let window: MessageText =
            if let title { "\(app) window \"\(private: title)\"" } else { "\(app) window without a title" }
        switch kind {
        case .managed:
            return Message(.info, "\(window) fills its slot")
        case .float(let reason):
            return Message(.info, "\(window) floats: \(reason)")
        case .notReady:
            return Message(.info, "\(window) doesn't say what it is yet")
        }
    }

    /// The window titled `title` of `app` goes in full screen, or out when not `isOn`.
    static func fullScreen(_ title: String?, of app: String, isOn: Bool) -> Message {
        let window: MessageText =
            if let title { "\(app) window \"\(private: title)\"" } else { "\(app) window without a title" }
        return Message(.info, isOn ? "\(window) goes full screen" : "\(window) leaves full screen")
    }

    /// Reduce motion was turned on, or off when not `isOn`.
    static func reduceMotion(isOn: Bool) -> Message {
        Message(.info, isOn ? "turned Reduce motion on" : "turned Reduce motion off")
    }

    /// Reduce motion couldn't be turned on, or off when not `isOn`, for the reason `defaults` gave.
    static func couldntSetReduceMotion(isOn: Bool, _ reason: String) -> Message {
        couldnt(isOn ? "turn Reduce motion on" : "turn Reduce motion off", MessageText(reason), level: .warn)
    }

    /// The Dock process didn't restart after Reduce motion changed, for the reason `killall` gave, so
    /// the change shows only once it does.
    static func couldntRestartDock(_ reason: String) -> Message {
        couldnt("restart the Dock for Reduce motion", MessageText(reason), level: .warn)
    }

    /// `app` keeps changing its window's frame, so it's left at `size`.
    static func keepsResizing(_ app: String, _ size: CGSize) -> Message {
        Message(.warn, "\(app) keeps resizing its window, leaving it at \(Int(size.width))x\(Int(size.height))")
    }
}

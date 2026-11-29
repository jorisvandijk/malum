@testable import MalumCore

extension AppNames {
    /// A few installed apps, for tests that name apps in a config file.
    static let sample = AppNames([
        LaunchableApp(name: "Finder", path: "/System/Library/CoreServices/Finder.app", bundleID: "com.apple.finder"),
        LaunchableApp(name: "kitty", path: "/Applications/kitty.app", bundleID: "net.kovidgoyal.kitty"),
        LaunchableApp(name: "LibreWolf", path: "/Applications/LibreWolf.app", bundleID: "net.librewolf.librewolf"),
        LaunchableApp(name: "Bitwarden", path: "/Applications/Bitwarden.app", bundleID: "com.bitwarden.desktop"),
        LaunchableApp(name: "mpv", path: "/Applications/mpv.app", bundleID: "io.mpv"),
        LaunchableApp(name: "Safari", path: "/Applications/Safari.app", bundleID: "com.apple.Safari"),
        LaunchableApp(
            name: "System Settings", path: "/System/Applications/System Settings.app",
            bundleID: "com.apple.systempreferences"),
        LaunchableApp(name: "Amphetamine", path: "/Applications/Amphetamine.app", bundleID: "com.if.Amphetamine"),
        LaunchableApp(
            name: "Home Assistant", path: "/Applications/Home Assistant.app", bundleID: "io.robbie.HomeAssistant"),
    ])

    /// What `FakeFileSystem` holds for the app `name` with `bundleID` in `/Applications`: its
    /// `Info.plist`, by path.
    static func bundle(_ name: String, _ bundleID: String) -> (path: String, text: String) {
        (
            "/Applications/\(name).app/Contents/Info.plist",
            """
            <?xml version="1.0" encoding="UTF-8"?>
            <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>\(bundleID)</string></dict></plist>
            """
        )
    }
}

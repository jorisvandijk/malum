/// Switches macOS's Reduce motion (Accessibility, Display), which turns the slide between Spaces
/// into a fade. The Dock process draws that switch and reads the setting only when it starts, so it
/// restarts after a change; with the Dock hidden, nothing shows of that.
struct ReduceMotion: Sendable {
    /// Where macOS keeps the setting.
    static let domain = "com.apple.universalaccess"
    /// The setting's key.
    static let key = "reduceMotion"
    /// The process that draws the switch between Spaces.
    static let dock = "Dock"

    /// Runs `defaults` and `killall`.
    let runner: any CommandRunner

    /// Turns Reduce motion on, or off when not `isOn`, unless it's that way already, and says what
    /// happened in `log`. False when macOS refused the change.
    @discardableResult
    func set(_ isOn: Bool, log: Log) async -> Bool {
        let current = await runner.run(Defaults.export(Self.domain))
        if current.status == 0, let preferences = Defaults.preferences(in: current.output),
            preferences[Self.key] as? Bool == isOn
        {
            return true
        }
        guard let value = PlistText.document(.boolean(isOn)) else { return false }
        let written = await runner.run(Defaults.write(Self.domain, Self.key, value))
        guard written.status == 0 else {
            log.report(.couldntSetReduceMotion(isOn: isOn, written.errors))
            return false
        }
        let restarted = await runner.run(Killall.restart(Self.dock))
        guard restarted.status == 0 || Killall.foundNothing(restarted) else {
            log.report(.couldntRestartDock(restarted.errors))
            return true
        }
        log.report(.reduceMotion(isOn: isOn))
        return true
    }
}

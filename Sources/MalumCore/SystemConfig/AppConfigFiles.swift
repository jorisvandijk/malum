import Foundation

/// The app config files part of system config: reads each app's file in `apps/` in dots, and
/// writes the config files, sets the preferences and installs the extensions it asks for.
@MainActor
public struct AppConfigFiles {
    /// The disk.
    private let files: any FileSystem
    /// Runs `defaults`, `codium` and `shasum`.
    private let runner: any CommandRunner
    /// Downloads MarkEdit's extensions.
    private let github: any GitHub
    /// Gets root for system-wide preferences.
    private let sudo: SudoSession
    /// Where the record of what Malum wrote is kept.
    private let state: StateFolder
    /// Where the home folder is.
    private let paths: Paths

    /// Creates the part, which works on `files`, sets preferences with `runner`, as root through
    /// `sudo` when they're system-wide, downloads extensions from `github`, and keeps its record in
    /// `state`.
    public init(
        files: any FileSystem, runner: any CommandRunner, github: any GitHub, sudo: SudoSession, state: StateFolder,
        paths: Paths
    ) {
        self.files = files
        self.runner = runner
        self.github = github
        self.sudo = sudo
        self.state = state
        self.paths = paths
    }

    /// Writes the config files and sets the preferences of each app in the dots folder `dots`, and
    /// removes the ones Malum wrote that no app asks for anymore, reporting each step as it goes.
    /// Says whether everything worked.
    public func run(dots: String, report: (Message) -> Void) async -> Bool {
        let folder = paths.appsFolder(in: dots)
        guard files.item(at: folder) == .directory else {
            report(.noAppsFolder(missing: folder))
            return true
        }
        guard let names = tomlFiles(in: folder, report: report) else { return false }
        var wanted: [(app: String, file: AppFile)] = []
        var preferences: [(app: String, preference: AppPreference)] = []
        var extensions: [String: [String]] = [:]
        var broken: Set<String> = []
        var waiting: Set<String> = []
        let apps = AppNames.installed(files: files, paths: paths)
        for fileName in names {
            let name = (fileName as NSString).deletingPathExtension
            guard let app = AppConfigs.app(named: name) else {
                report(.unknownApp(name))
                continue
            }
            if let container = app.container, files.item(at: "\(paths.home)/\(container)") == nil {
                report(.notOpenedYet(app: name))
                waiting.insert(name)
                continue
            }
            guard let settings = read(app, from: "\(folder)/\(fileName)", apps: apps, report: report) else {
                broken.insert(name)
                continue
            }
            wanted += settings.files.map { (name, $0) }
            preferences += settings.preferences.map { (name, $0) }
            extensions[name] = settings.extensions
        }
        let keeping = broken.union(waiting)
        let wrote = AppFileWriter(files: files, state: state, paths: paths).write(
            wanted, keeping: keeping, report: report)
        let set = await AppPreferenceWriter(runner: runner, files: files, sudo: sudo, state: state).write(
            preferences, keeping: keeping, report: report)
        let installed = await install(extensions, keeping: keeping, report: report)
        return wrote && set && installed && broken.isEmpty
    }

    /// Installs the extensions each app lists in `ids` and uninstalls the unlisted ones, except for
    /// the apps in `keeping`: an error in an app's file keeps its extensions as they are. Says
    /// whether it worked.
    private func install(_ ids: [String: [String]], keeping: Set<String>, report: (Message) -> Void) async -> Bool {
        var succeeded = true
        for app in AppConfigs.all where !keeping.contains(app.name) {
            let listed = ids[app.name] ?? []
            switch app.extensions {
            case .vscodium:
                succeeded =
                    await VSCodiumExtensions(runner: runner, files: files, state: state).run(listed, report: report)
                    && succeeded
            case .markEdit(let scripts):
                let installer = MarkEditExtensions(
                    github: github, runner: runner, files: files, state: state, scripts: "\(paths.home)/\(scripts)")
                succeeded = await installer.run(listed, report: report) && succeeded
            case nil:
                continue
            }
        }
        return succeeded
    }

    /// The names of the TOML files in `folder`, sorted, or nil after reporting why they can't be listed.
    private func tomlFiles(in folder: String, report: (Message) -> Void) -> [String]? {
        do {
            return try files.contents(of: folder).filter { ($0 as NSString).pathExtension == Paths.tomlExtension }
                .sorted()
        } catch {
            report(.failed(.writeAppFiles, error))
            return nil
        }
    }

    /// What `app` asks for in its file at `path`, with each app's name looked up in `apps`, or nil
    /// when an error in it stops it.
    private func read(
        _ app: AppConfig, from path: String, apps: AppNames, report: (Message) -> Void
    ) -> AppSettings? {
        let fileName = Paths.appFile(named: app.name)
        let fixFirst = Message.needsFix(.writeAppFiles(of: app.name), path)
        var reader: TableReader
        do {
            reader = try TableReader(try files.read(path), file: fileName)
        } catch let problem as ConfigProblem {
            report(problem.message)
            report(fixFirst)
            return nil
        } catch {
            report(.failed(.writeAppFiles(of: app.name), error))
            return nil
        }
        let settings = app.read(&reader, home: paths.home, apps: apps)
        reader.problems.map(\.message).forEach(report)
        guard !reader.hasErrors else {
            report(fixFirst)
            return nil
        }
        return settings
    }
}

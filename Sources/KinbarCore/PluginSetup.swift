import Foundation

/// Whether the Kinbar Claude Code plugin is feeding the app.
public enum PluginSetupState: Equatable {
    /// The hook has written state: everything works.
    case active
    /// The plugin is installed but no session has run a hook yet (existing sessions only start
    /// reporting after their next prompt).
    case installedWaiting
    /// The plugin is not installed: Kinbar only sees the coarse status from Claude Code's registry.
    case missing
}

/// Detects and installs the Kinbar plugin (`/plugin marketplace add ALU-syntax/kinbar`,
/// `/plugin install kinbar@kinbar`) for people who installed only the app, e.g. with Homebrew.
public enum PluginSetup {
    public static let marketplaceSource = "ALU-syntax/kinbar"
    public static let pluginName = "kinbar"
    public static let pluginId = "kinbar@kinbar"

    /// Arguments for the `claude` CLI, in order.
    public static let installSteps: [[String]] = [
        ["plugin", "marketplace", "add", marketplaceSource],
        ["plugin", "install", pluginId, "--scope", "user"],
    ]

    /// The same steps as slash commands, for pasting into Claude Code.
    public static let slashCommands = """
    /plugin marketplace add \(marketplaceSource)
    /plugin install \(pluginId)
    """

    public static func state(hasHookData: Bool, pluginInstalled: Bool) -> PluginSetupState {
        if hasHookData { return .active }
        return pluginInstalled ? .installedWaiting : .missing
    }

    /// Looks in `~/.claude/plugins/installed_plugins.json` (an internal Claude Code file, read
    /// tolerantly) and falls back to the plugin cache folders.
    public static func isInstalled(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let plugins = home.appendingPathComponent(".claude/plugins", isDirectory: true)
        if let json = JSONFile.object(at: plugins.appendingPathComponent("installed_plugins.json")) {
            let entries = (json["plugins"] as? [String: Any]) ?? json
            if entries.keys.contains(where: { $0 == pluginName || $0.hasPrefix(pluginName + "@") }) { return true }
        }
        let cache = plugins.appendingPathComponent("cache", isDirectory: true)
        return JSONFile.files(in: cache).contains { marketplace in
            FileManager.default.fileExists(atPath: marketplace.appendingPathComponent(pluginName).path)
        }
    }

    /// Where the `claude` CLI usually lives. GUI apps do not get the shell's PATH.
    public static func claudeCandidates(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String] {
        let h = home.path
        return ["\(h)/.local/bin/claude", "\(h)/.claude/local/claude", "/opt/homebrew/bin/claude",
                "/usr/local/bin/claude", "\(h)/.npm-global/bin/claude", "\(h)/.bun/bin/claude", "\(h)/.volta/bin/claude"]
    }

    public static func findClaude(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                  isExecutable: (String) -> Bool) -> String? {
        claudeCandidates(home: home).first(where: isExecutable)
    }

    public struct InstallResult: Equatable {
        public var succeeded: Bool
        /// Combined output of every step, for showing when something fails.
        public var log: String
    }

    /// Runs the install steps. Adding a marketplace that already exists fails harmlessly, so only
    /// the final `plugin install` decides success.
    public static func install(claude: String, runner: CommandRunning, timeout: TimeInterval = 180) -> InstallResult {
        var log = ""
        var lastSucceeded = false
        for args in installSteps {
            log += "$ claude \(args.joined(separator: " "))\n"
            if let r = runner.run(claude, args, timeout: timeout) {
                log += r.output.trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
                if r.status != 0 { log += "(exit \(r.status))\n" }
                lastSucceeded = r.succeeded
            } else {
                log += "(could not run or timed out)\n"
                lastSucceeded = false
            }
        }
        return InstallResult(succeeded: lastSucceeded, log: log)
    }
}

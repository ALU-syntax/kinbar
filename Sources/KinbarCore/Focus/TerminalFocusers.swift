import Foundation

/// Everything a focuser can use. `chain` lets tmux hand the outer terminal back to the others.
public struct FocusContext {
    public var runner: CommandRunning
    public var environment: FocusEnvironment
    public var chain: TerminalFocusChain
}

/// Brings one kind of terminal to the front. Returns true when it found and focused the TTY.
public protocol TerminalFocuser {
    var name: String { get }
    func focus(_ target: FocusTarget, in context: FocusContext) -> Bool
}

/// Tries each focuser in order. Status monitoring works in every terminal; only focusing is
/// terminal-specific, with a generic "activate the owning app" fallback at the end.
public struct TerminalFocusChain {
    public var focusers: [TerminalFocuser]
    public init(focusers: [TerminalFocuser] = TerminalFocusChain.standard) { self.focusers = focusers }

    public static let standard: [TerminalFocuser] = [
        TmuxFocuser(), ITermFocuser(), TerminalAppFocuser(), WezTermFocuser(), KittyFocuser(), OwningAppFocuser(),
    ]

    /// Returns the name of the focuser that succeeded, or nil.
    @discardableResult
    public func focus(_ target: FocusTarget, runner: CommandRunning, environment: FocusEnvironment,
                      excluding: Set<String> = []) -> String? {
        guard target.isValid else { return nil }
        let context = FocusContext(runner: runner, environment: environment, chain: self)
        for f in focusers where !excluding.contains(f.name) {
            if f.focus(target, in: context) { return f.name }
        }
        return nil
    }
}

// MARK: - AppleScript terminals

enum AppleScript {
    static func run(_ source: String, _ context: FocusContext) -> Bool {
        context.runner.run("/usr/bin/osascript", ["-e", source], timeout: 5)?
            .output.trimmingCharacters(in: .whitespacesAndNewlines) == "ok"
    }
}

public struct ITermFocuser: TerminalFocuser {
    public let name = "iTerm2"
    public static let bundleIdentifier = "com.googlecode.iterm2"
    public init() {}

    public static func script(tty: String) -> String {
        """
        tell application "iTerm2"
          repeat with w in windows
            repeat with t in tabs of w
              repeat with s in sessions of t
                if tty of s is "\(tty)" then
                  select w
                  tell t to select
                  tell s to select
                  activate
                  return "ok"
                end if
              end repeat
            end repeat
          end repeat
        end tell
        return "miss"
        """
    }

    public func focus(_ target: FocusTarget, in context: FocusContext) -> Bool {
        guard context.environment.runningBundleIdentifiers.contains(Self.bundleIdentifier) else { return false }
        return AppleScript.run(Self.script(tty: target.tty), context)
    }
}

public struct TerminalAppFocuser: TerminalFocuser {
    public let name = "Terminal"
    public static let bundleIdentifier = "com.apple.Terminal"
    public init() {}

    public static func script(tty: String) -> String {
        """
        tell application "Terminal"
          repeat with w in windows
            repeat with t in tabs of w
              if tty of t is "\(tty)" then
                set selected tab of w to t
                set index of w to 1
                activate
                return "ok"
              end if
            end repeat
          end repeat
        end tell
        return "miss"
        """
    }

    public func focus(_ target: FocusTarget, in context: FocusContext) -> Bool {
        guard context.environment.runningBundleIdentifiers.contains(Self.bundleIdentifier) else { return false }
        return AppleScript.run(Self.script(tty: target.tty), context)
    }
}

// MARK: - WezTerm

public struct WezTermFocuser: TerminalFocuser {
    public let name = "WezTerm"
    public static let bundleIdentifier = "com.github.wez.wezterm"
    public init() {}

    public struct Pane: Equatable { public var paneId: Int; public var tty: String }

    /// Parses `wezterm cli list --format json`.
    public static func parsePanes(_ json: String) -> [Pane] {
        guard let data = json.data(using: .utf8),
              let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return [] }
        return rows.compactMap { row in
            guard let id = (row["pane_id"] as? NSNumber)?.intValue, let tty = row["tty_name"] as? String else { return nil }
            return Pane(paneId: id, tty: tty)
        }
    }

    public func focus(_ target: FocusTarget, in context: FocusContext) -> Bool {
        let env = context.environment
        guard env.runningBundleIdentifiers.contains(Self.bundleIdentifier),
              let cli = CommandLocator.find("wezterm", extra: ["/Applications/WezTerm.app/Contents/MacOS/wezterm"],
                                            isExecutable: env.isExecutable(_:)),
              let list = context.runner.run(cli, ["cli", "list", "--format", "json"], timeout: 3), list.succeeded,
              let pane = Self.parsePanes(list.output).first(where: { $0.tty == target.tty }),
              context.runner.run(cli, ["cli", "activate-pane", "--pane-id", String(pane.paneId)], timeout: 3)?.succeeded == true
        else { return false }
        _ = env.activateApp(bundleIdentifier: Self.bundleIdentifier)
        return true
    }
}

// MARK: - kitty

/// Needs `allow_remote_control yes` (and usually `listen_on`) in kitty.conf.
public struct KittyFocuser: TerminalFocuser {
    public let name = "kitty"
    public static let bundleIdentifier = "net.kovidgoyal.kitty"
    public init() {}

    public struct Window: Equatable { public var id: Int; public var pids: [Int32] }

    /// Parses `kitty @ ls`: OS windows → tabs → windows, each with the shell `pid` and
    /// `foreground_processes`.
    public static func parseWindows(_ json: String) -> [Window] {
        guard let data = json.data(using: .utf8),
              let osWindows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return [] }
        var out: [Window] = []
        for os in osWindows {
            for tab in os["tabs"] as? [[String: Any]] ?? [] {
                for w in tab["windows"] as? [[String: Any]] ?? [] {
                    guard let id = (w["id"] as? NSNumber)?.intValue else { continue }
                    var pids: [Int32] = []
                    if let pid = (w["pid"] as? NSNumber)?.int32Value { pids.append(pid) }
                    for fg in w["foreground_processes"] as? [[String: Any]] ?? [] {
                        if let pid = (fg["pid"] as? NSNumber)?.int32Value { pids.append(pid) }
                    }
                    out.append(Window(id: id, pids: pids))
                }
            }
        }
        return out
    }

    public func focus(_ target: FocusTarget, in context: FocusContext) -> Bool {
        let env = context.environment
        guard env.runningBundleIdentifiers.contains(Self.bundleIdentifier),
              let cli = CommandLocator.find("kitty", extra: ["/Applications/kitty.app/Contents/MacOS/kitty"],
                                            isExecutable: env.isExecutable(_:)),
              let list = context.runner.run(cli, ["@", "ls"], timeout: 3), list.succeeded else { return false }
        let match = Self.parseWindows(list.output).first { w in
            w.pids.contains { pid in pid == target.pid || env.tty(of: pid) == target.tty }
        }
        guard let match,
              context.runner.run(cli, ["@", "focus-window", "--match", "id:\(match.id)"], timeout: 3)?.succeeded == true
        else { return false }
        _ = env.activateApp(bundleIdentifier: Self.bundleIdentifier)
        return true
    }
}

// MARK: - tmux

/// Selects the tmux pane, then focuses the terminal that shows the attached client.
public struct TmuxFocuser: TerminalFocuser {
    public let name = "tmux"
    public init() {}

    public struct Pane: Equatable { public var tty: String; public var session: String; public var target: String }
    public struct Client: Equatable { public var tty: String; public var session: String; public var pid: Int32? }

    static let paneFormat = "#{pane_tty}\t#{session_name}\t#{session_name}:#{window_index}.#{pane_index}"
    static let clientFormat = "#{client_tty}\t#{client_session}\t#{client_pid}"

    /// Parses `tmux list-panes -a -F '<tty>\t<session>\t<session>:<window>.<pane>'`.
    public static func parsePanes(_ text: String) -> [Pane] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f.count == 3, f[0].hasPrefix("/dev/") else { return nil }
            return Pane(tty: f[0], session: f[1], target: f[2])
        }
    }

    /// Parses `tmux list-clients -F '<tty>\t<session>\t<pid>'`.
    public static func parseClients(_ text: String) -> [Client] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f.count == 3, f[0].hasPrefix("/dev/") else { return nil }
            return Client(tty: f[0], session: f[1], pid: Int32(f[2]))
        }
    }

    public func focus(_ target: FocusTarget, in context: FocusContext) -> Bool {
        let env = context.environment
        guard let tmux = CommandLocator.find("tmux", isExecutable: env.isExecutable(_:)),
              let panes = context.runner.run(tmux, ["list-panes", "-a", "-F", Self.paneFormat], timeout: 2), panes.succeeded,
              let pane = Self.parsePanes(panes.output).first(where: { $0.tty == target.tty }) else { return false }
        _ = context.runner.run(tmux, ["select-window", "-t", pane.target], timeout: 2)
        _ = context.runner.run(tmux, ["select-pane", "-t", pane.target], timeout: 2)
        // Bring up the terminal showing a client attached to that session.
        let clients = context.runner.run(tmux, ["list-clients", "-F", Self.clientFormat], timeout: 2)
            .map { Self.parseClients($0.output) } ?? []
        for client in clients where client.session == pane.session {
            if context.chain.focus(FocusTarget(tty: client.tty, pid: client.pid), runner: context.runner,
                                   environment: env, excluding: [name]) != nil {
                return true
            }
        }
        return true   // the pane is selected even if no attached terminal could be raised
    }
}

// MARK: - Generic fallback

/// Walks up from the claude process to the first ancestor inside a `.app` bundle (VS Code,
/// Cursor, Ghostty, Alacritty, …) and activates that app.
public struct OwningAppFocuser: TerminalFocuser {
    public let name = "app"
    public init() {}

    public func focus(_ target: FocusTarget, in context: FocusContext) -> Bool {
        let env = context.environment
        guard let pid = target.pid else { return false }
        for ancestor in ProcessTree.ancestors(of: pid, parent: env.parentPid(of:)) {
            if let path = env.executablePath(of: ancestor), let bundle = ProcessTree.appBundlePath(fromExecutable: path) {
                return env.activateApp(bundlePath: bundle)
            }
        }
        return false
    }
}

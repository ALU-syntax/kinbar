import Darwin
import Foundation

/// The session to bring to the front: its controlling terminal and, if known, the claude PID.
public struct FocusTarget: Equatable {
    public var tty: String
    public var pid: Int32?
    public init(tty: String, pid: Int32? = nil) { self.tty = tty; self.pid = pid }

    /// Only plain device paths like `/dev/ttys004` are accepted (they end up inside scripts).
    public var isValid: Bool { tty.range(of: #"^/dev/tty[A-Za-z0-9]+$"#, options: .regularExpression) != nil }
}

public struct CommandResult: Equatable {
    public var status: Int32
    public var output: String
    public init(status: Int32, output: String) { self.status = status; self.output = output }
    public var succeeded: Bool { status == 0 }
}

/// Runs external commands (osascript, wezterm, kitty, tmux). Injected so tests can fake it.
public protocol CommandRunning {
    func run(_ executable: String, _ arguments: [String], timeout: TimeInterval) -> CommandResult?
}

/// What the focusers need to know about the machine. The app implements it with AppKit.
public protocol FocusEnvironment {
    /// Bundle identifiers of running GUI apps.
    var runningBundleIdentifiers: Set<String> { get }
    func isExecutable(_ path: String) -> Bool
    func activateApp(bundleIdentifier: String) -> Bool
    /// Activates the running app whose bundle lives at `path` (e.g. `/Applications/Foo.app`).
    func activateApp(bundlePath: String) -> Bool
    func parentPid(of pid: Int32) -> Int32?
    func executablePath(of pid: Int32) -> String?
    func tty(of pid: Int32) -> String?
}

/// Real command runner backed by `Process`, with a timeout so a hung CLI never blocks focusing.
public struct ProcessCommandRunner: CommandRunning {
    /// Also capture stderr (for showing error messages to the user).
    public var includeErrorOutput: Bool
    /// Extra environment variables, merged over the app's own environment.
    public var environment: [String: String]

    public init(includeErrorOutput: Bool = false, environment: [String: String] = [:]) {
        self.includeErrorOutput = includeErrorOutput
        self.environment = environment
    }

    /// A PATH with the usual tool locations, since GUI apps start with a minimal one.
    public static func toolPath(home: String = NSHomeDirectory()) -> String {
        let base = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let extra = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        return (extra + base.split(separator: ":").map(String.init)).reduce(into: [String]()) { out, dir in
            if !dir.isEmpty && !out.contains(dir) { out.append(dir) }
        }.joined(separator: ":")
    }

    public func run(_ executable: String, _ arguments: [String], timeout: TimeInterval) -> CommandResult? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = arguments
        let out = Pipe()
        p.standardOutput = out
        p.standardError = includeErrorOutput ? out : FileHandle.nullDevice
        if !environment.isEmpty {
            p.environment = ProcessInfo.processInfo.environment.merging(environment) { $1 }
        }
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        // Read concurrently so a large output cannot fill the pipe and deadlock.
        var data = Data()
        let reader = DispatchQueue(label: "kinbar.command-output")
        let group = DispatchGroup()
        group.enter()
        reader.async { data = out.fileHandleForReading.readDataToEndOfFile(); group.leave() }
        let deadline = Date().addingTimeInterval(timeout)
        while p.isRunning && Date() < deadline { usleep(10_000) }
        if p.isRunning {
            p.terminate()
            _ = group.wait(timeout: .now() + 1)
            return nil
        }
        group.wait()
        return CommandResult(status: p.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }
}

/// Finds CLI tools a GUI app cannot rely on `PATH` for.
public enum CommandLocator {
    public static let searchDirectories = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/run/current-system/sw/bin"]

    public static func find(_ name: String, extra: [String] = [], isExecutable: (String) -> Bool) -> String? {
        (extra + searchDirectories.map { "\($0)/\(name)" }).first(where: isExecutable)
    }
}

/// Process-tree helpers.
public enum ProcessTree {
    /// `/Applications/WezTerm.app/Contents/MacOS/wezterm-gui` → `/Applications/WezTerm.app`.
    /// Uses the outermost `.app` so helpers nested inside an app resolve to the app itself.
    public static func appBundlePath(fromExecutable path: String) -> String? {
        guard let range = path.range(of: ".app/") else { return nil }
        let bundle = String(path[..<range.lowerBound]) + ".app"
        return bundle.hasPrefix("/") ? bundle : nil
    }

    /// `pid`, its parent, grandparent, … up to (excluding) launchd.
    public static func ancestors(of pid: Int32, parent: (Int32) -> Int32?, limit: Int = 64) -> [Int32] {
        var chain: [Int32] = []
        var current: Int32? = pid
        while let p = current, p > 1, chain.count < limit, !chain.contains(p) {
            chain.append(p)
            current = parent(p)
        }
        return chain
    }
}

extension SystemProcessInspector {
    public func parentPid(of pid: Int32) -> Int32? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let ppid = info.kp_eproc.e_ppid
        return ppid > 0 ? ppid : nil
    }

    public func executablePath(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(cString: buffer) : nil
    }
}

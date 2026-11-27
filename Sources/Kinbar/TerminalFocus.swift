import AppKit
import KinbarCore

/// Focuses a session's terminal tab on a background queue, using the terminal focuser chain.
enum TerminalFocus {
    private static let queue = DispatchQueue(label: "io.github.alu-syntax.kinbar.focus", qos: .userInitiated)
    static let chain = TerminalFocusChain()

    /// `completion` runs on the focus queue with the name of the focuser that succeeded, if any.
    static func focus(tty: String, pid: Int32?, completion: ((String?) -> Void)? = nil) {
        let target = FocusTarget(tty: tty, pid: pid)
        guard target.isValid else { completion?(nil); return }
        queue.async {
            let result = chain.focus(target, runner: ProcessCommandRunner(), environment: SystemFocusEnvironment())
            if result == nil { NSLog("Kinbar: no terminal found for \(tty)") }
            completion?(result)
        }
    }
}

/// AppKit-backed answers for the focusers.
struct SystemFocusEnvironment: FocusEnvironment {
    private let processes = SystemProcessInspector()

    var runningBundleIdentifiers: Set<String> {
        Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    }

    func isExecutable(_ path: String) -> Bool { FileManager.default.isExecutableFile(atPath: path) }

    func activateApp(bundleIdentifier: String) -> Bool {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first else { return false }
        return app.activate(options: [.activateIgnoringOtherApps])
    }

    func activateApp(bundlePath: String) -> Bool {
        let url = URL(fileURLWithPath: bundlePath).standardizedFileURL
        guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleURL?.standardizedFileURL == url })
        else { return false }
        return app.activate(options: [.activateIgnoringOtherApps])
    }

    func parentPid(of pid: Int32) -> Int32? { processes.parentPid(of: pid) }
    func executablePath(of pid: Int32) -> String? { processes.executablePath(of: pid) }
    func tty(of pid: Int32) -> String? { processes.tty(of: pid) }
}

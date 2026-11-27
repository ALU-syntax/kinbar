import AppKit

/// Brings the terminal tab that owns a TTY to the front, using AppleScript.
enum TerminalFocus {
    private static let queue = DispatchQueue(label: "io.github.alu-syntax.kinbar.focus", qos: .userInitiated)

    static func iTermScript(tty: String) -> String {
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

    static func terminalScript(tty: String) -> String {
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

    /// Runs AppleScript through `/usr/bin/osascript`. (NSAppleScript is main-thread only and
    /// hung when used from a background queue.) Returns trimmed stdout, or nil on failure/timeout.
    static func run(_ source: String, timeout: TimeInterval = 5) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", source]
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        do { try p.run() } catch { return nil }
        let deadline = Date().addingTimeInterval(timeout)
        while p.isRunning && Date() < deadline { usleep(20_000) }
        if p.isRunning {
            p.terminate()
            NSLog("Kinbar: AppleScript timed out")
            return nil
        }
        let message = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        if !message.isEmpty { NSLog("Kinbar: AppleScript error: \(message)") }
        return String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isValidTTY(_ tty: String) -> Bool {
        tty.range(of: #"^/dev/tty[A-Za-z0-9]+$"#, options: .regularExpression) != nil
    }

    /// Runs asynchronously; `completion` (on the focus queue) gets whether a tab was found.
    static func focus(tty: String, completion: ((Bool) -> Void)? = nil) {
        // TTYs are device paths like /dev/ttys004; refuse anything else before building a script.
        guard isValidTTY(tty) else { completion?(false); return }
        queue.async {
            let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
            var scripts: [String] = []
            if running.contains("com.googlecode.iterm2") { scripts.append(iTermScript(tty: tty)) }
            if running.contains("com.apple.Terminal") { scripts.append(terminalScript(tty: tty)) }
            for source in scripts where run(source) == "ok" {
                completion?(true)
                return
            }
            completion?(false)
        }
    }
}

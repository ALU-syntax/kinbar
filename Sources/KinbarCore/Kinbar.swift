import Foundation

/// Static identity of the app, shared by the app target and tests.
public enum Kinbar {
    public static let name = "Kinbar"
    public static let bundleIdentifier = "io.github.alu-syntax.kinbar"

    /// Distributed notifications used for testing and global hotkeys.
    public static let openNotification = "io.github.alu-syntax.kinbar.open"
    public static let closeNotification = "io.github.alu-syntax.kinbar.close"

    /// Directory written by the Kinbar hook: `~/.claude/kinbar/`.
    public static func stateDirectory(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".claude/kinbar", isDirectory: true)
    }

    /// Claude Code's own (internal, undocumented) session registry: `~/.claude/sessions/`.
    public static func registryDirectory(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".claude/sessions", isDirectory: true)
    }
}

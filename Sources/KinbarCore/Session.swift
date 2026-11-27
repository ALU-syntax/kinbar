import Foundation

/// What a Claude Code session is doing right now.
public enum SessionStatus: String, Equatable, Sendable {
    /// Claude is thinking or running tools.
    case working
    /// Claude is blocked on the user (a permission prompt, a question).
    case waiting
    /// The turn is over; Claude waits for the next prompt.
    case idle
    /// The turn ended with an API error (rate limit, auth, …).
    case error

    /// Statuses that need the user's attention.
    public var needsInput: Bool { self == .waiting || self == .error }

    /// Maps the `status` field of Claude Code's internal session registry.
    /// Unknown values map to `nil` so callers can fall back to hook data.
    public init?(registryValue: String) {
        switch registryValue {
        case "busy": self = .working
        case "waiting", "blocked": self = .waiting
        case "idle": self = .idle
        default: return nil
        }
    }
}

/// One running Claude Code session, merged from hook state and the registry.
public struct Session: Equatable, Sendable {
    public var id: String
    public var pid: Int32?
    public var name: String
    public var cwd: String
    public var status: SessionStatus
    /// Start of the current turn while working; otherwise the time of the last status change.
    public var since: Date
    /// Short live activity, e.g. `Edit OrderController.php` or `Permission: Run tests`.
    public var activity: String?
    /// Controlling terminal, e.g. `/dev/ttys004`.
    public var tty: String?

    public init(id: String, pid: Int32?, name: String, cwd: String, status: SessionStatus,
                since: Date, activity: String?, tty: String?) {
        self.id = id; self.pid = pid; self.name = name; self.cwd = cwd
        self.status = status; self.since = since; self.activity = activity; self.tty = tty
    }
}

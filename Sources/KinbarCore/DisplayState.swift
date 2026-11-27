import Foundation

/// What a session looks like on screen: status plus the in-memory "finished, not yet seen" flag.
public enum DisplayState: String, CaseIterable, Sendable {
    case working, waiting, error, done, idle

    public init(status: SessionStatus, unseenDone: Bool) {
        switch status {
        case .working: self = .working
        case .waiting: self = .waiting
        case .error: self = .error
        case .idle: self = unseenDone ? .done : .idle
        }
    }

    public var pose: Pose {
        switch self {
        case .working: return .working
        case .waiting: return .waiting
        case .error: return .error
        case .done: return .done
        case .idle: return .sleeping
        }
    }
}

/// Avatar poses. Each pose has its own animation.
public enum Pose: String, CaseIterable, Sendable {
    case working, waiting, done, sleeping, error
    /// No sessions at all: a grey, resting pet.
    case empty
}

/// Counts for the Control Strip button and the menu bar title.
public struct SessionSummary: Equatable {
    public var working = 0
    public var needsInput = 0
    public var done = 0
    public var total = 0
    /// Pose for the global button: waiting > error > done > working > sleeping, or `empty`.
    public var pose: Pose = .empty

    public init(states: [DisplayState]) {
        total = states.count
        working = states.filter { $0 == .working }.count
        needsInput = states.filter { $0 == .waiting || $0 == .error }.count
        done = states.filter { $0 == .done }.count
        if states.isEmpty {
            pose = .empty
        } else {
            let poses = Set(states.map(\.pose))
            pose = [Pose.waiting, .error, .done, .working].first(where: poses.contains) ?? .sleeping
        }
    }

    /// Plain count text such as `2 !1 ✓3` (empty when there is nothing to show).
    public var countText: String { countParts.map(\.text).joined(separator: " ") }

    public enum Kind: Equatable { case working, needsInput, done }
    public var countParts: [(kind: Kind, text: String)] {
        var parts: [(Kind, String)] = []
        if working > 0 { parts.append((.working, "\(working)")) }
        if needsInput > 0 { parts.append((.needsInput, "!\(needsInput)")) }
        if done > 0 { parts.append((.done, "✓\(done)")) }
        return parts
    }
}

/// Compact durations: `42s`, `7m`, `1h05m`.
public enum ShortDuration {
    public static func format(_ interval: TimeInterval) -> String {
        let s = max(0, Int(interval))
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m" }
        return String(format: "%dh%02dm", s / 3600, (s % 3600) / 60)
    }

    public static func since(_ date: Date, now: Date = Date()) -> String {
        format(now.timeIntervalSince(date))
    }
}

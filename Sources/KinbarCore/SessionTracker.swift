import Foundation

/// Status changes worth signalling to the user (the Control Strip button flashes for these).
public struct SessionChanges: Equatable {
    /// Sessions that just went working → idle.
    public var finished: [String] = []
    /// Sessions that just entered `waiting` or `error`.
    public var needsInput: [String] = []
    public var isEmpty: Bool { finished.isEmpty && needsInput.isEmpty }
}

/// Remembers previous statuses to detect "finished, not yet seen" and "needs input" transitions.
/// Kept in memory only.
public final class SessionTracker {
    private var lastStatus: [String: SessionStatus] = [:]
    public private(set) var unseenDone: Set<String> = []

    public init() {}

    @discardableResult
    public func update(_ sessions: [Session]) -> SessionChanges {
        var changes = SessionChanges()
        let alive = Set(sessions.map(\.id))
        for s in sessions {
            let previous = lastStatus[s.id]
            if previous == .working && s.status == .idle {
                unseenDone.insert(s.id)
                changes.finished.append(s.id)
            }
            if let previous, previous != s.status, s.status.needsInput {
                changes.needsInput.append(s.id)
            }
            if s.status == .working { unseenDone.remove(s.id) }
            lastStatus[s.id] = s.status
        }
        unseenDone.formIntersection(alive)
        lastStatus = lastStatus.filter { alive.contains($0.key) }
        return changes
    }

    public func isUnseenDone(_ id: String) -> Bool { unseenDone.contains(id) }
    public func markSeen(_ id: String) { unseenDone.remove(id) }
    public func markAllSeen() { unseenDone.removeAll() }
}

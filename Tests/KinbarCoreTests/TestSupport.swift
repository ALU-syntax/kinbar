import Foundation
@testable import KinbarCore

struct FakeProcesses: ProcessInspecting {
    var alive: Set<Int32>
    var ttys: [Int32: String] = [:]
    func isAlive(_ pid: Int32) -> Bool { alive.contains(pid) }
    func tty(of pid: Int32) -> String? { ttys[pid] }
}

enum Fixtures {
    static var root: URL { Bundle.module.url(forResource: "Fixtures", withExtension: nil)! }
    static var state: URL { root.appendingPathComponent("state") }
    static var sessions: URL { root.appendingPathComponent("sessions") }
    /// The fixture events are around this time.
    static let now = Date(timeIntervalSince1970: 1_795_800_060)
}

func hook(_ sid: String = "s1", _ event: String, at: TimeInterval = 1000, pid: Int32? = 42,
          tty: String? = nil, turn: TimeInterval? = nil, _ extra: [String: Any] = [:]) -> HookRecord {
    var payload: [String: Any] = ["session_id": sid, "hook_event_name": event, "cwd": "/work/\(sid)"]
    payload.merge(extra) { $1 }
    return HookRecord(sessionId: sid, event: event, at: Date(timeIntervalSince1970: at), payload: payload,
                      pid: pid, tty: tty, turnStart: turn.map { Date(timeIntervalSince1970: $0) })
}

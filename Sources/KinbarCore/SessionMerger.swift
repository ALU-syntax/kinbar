import Foundation

/// Merges hook state and registry entries into one list of live sessions.
///
/// Rules (per `sessionId`):
/// - PID comes from the hook's `.proc`, else the registry. A known but dead PID drops the session;
///   without a PID the session is dropped once its last event is older than `staleAfter`.
/// - Status comes from the last hook event, unless the registry is more than `registryLead` newer
///   with a different status (e.g. the user pressed Esc and no `Stop` fired). Then the registry wins
///   and the activity is cleared.
/// - Name is the registry `name`, else the last path component of `cwd`.
/// - TTY comes from `.proc`, else from the process table.
/// - `since` is the start of the turn while working, else the time of the last event.
public struct SessionMerger {
    public var staleAfter: TimeInterval = 6 * 3600
    public var registryLead: TimeInterval = 1.5
    public var processes: ProcessInspecting

    public init(processes: ProcessInspecting = SystemProcessInspector()) {
        self.processes = processes
    }

    public func merge(hooks: [String: HookRecord], registry: [String: RegistryEntry], now: Date = Date()) -> [Session] {
        var sessions: [Session] = []
        for sid in Set(hooks.keys).union(registry.keys) {
            let hook = hooks[sid], reg = registry[sid]
            let pid = hook?.pid ?? reg?.pid
            if let pid {
                guard processes.isAlive(pid) else { continue }
            } else if let hook, now.timeIntervalSince(hook.at) > staleAfter {
                continue
            }

            var status = reg?.status ?? .idle
            var since = reg?.at ?? hook?.at ?? now
            var activity: String?
            if let hook {
                if let interpreted = HookEvent.interpret(event: hook.event, payload: hook.payload) {
                    if let reg, let regStatus = reg.status, reg.at.timeIntervalSince(hook.at) > registryLead,
                       regStatus != interpreted.status {
                        status = regStatus
                        since = reg.at
                    } else {
                        status = interpreted.status
                        activity = interpreted.activity
                        since = status == .working ? (hook.turnStart ?? hook.at) : hook.at
                    }
                } else if reg?.status == nil {
                    // Event without status meaning (e.g. idle notification) and no registry: assume idle.
                    status = .idle
                    since = hook.at
                }
            }

            let cwd = (hook?.payload["cwd"] as? String) ?? reg?.cwd ?? ""
            let folder = (cwd as NSString).lastPathComponent
            let name = reg?.name ?? (folder.isEmpty ? String(sid.prefix(8)) : folder)
            let tty = hook?.tty ?? pid.flatMap(processes.tty(of:))
            sessions.append(Session(id: sid, pid: pid, name: name, cwd: cwd, status: status,
                                    since: since, activity: activity, tty: tty))
        }
        return sessions.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }
}

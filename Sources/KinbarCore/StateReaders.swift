import Foundation

/// The last hook event recorded for a session in `~/.claude/kinbar/<sid>.json`,
/// plus the `.proc` (`"<pid> <tty>"`) and `.turn` (epoch seconds) side files.
public struct HookRecord {
    public var sessionId: String
    public var event: String
    public var at: Date
    public var payload: [String: Any]
    public var pid: Int32?
    public var tty: String?
    public var turnStart: Date?

    public init(sessionId: String, event: String, at: Date, payload: [String: Any],
                pid: Int32? = nil, tty: String? = nil, turnStart: Date? = nil) {
        self.sessionId = sessionId; self.event = event; self.at = at; self.payload = payload
        self.pid = pid; self.tty = tty; self.turnStart = turnStart
    }
}

/// One entry of Claude Code's internal registry `~/.claude/sessions/<pid>.json`.
/// The format is undocumented, so every field except `pid` and `sessionId` is optional.
public struct RegistryEntry: Equatable {
    public var sessionId: String
    public var pid: Int32
    public var name: String?
    public var cwd: String?
    public var status: SessionStatus?
    public var at: Date

    public init(sessionId: String, pid: Int32, name: String? = nil, cwd: String? = nil,
                status: SessionStatus? = nil, at: Date) {
        self.sessionId = sessionId; self.pid = pid; self.name = name; self.cwd = cwd
        self.status = status; self.at = at
    }
}

enum JSONFile {
    static func object(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func number(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue
    }

    static func files(in directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }
}

/// Reads the state files written by the Kinbar hook.
public struct HookStateReader {
    public var directory: URL
    public init(directory: URL) { self.directory = directory }

    /// Session ids must be plain file names (the hook enforces the same rule).
    public static func isValidSessionId(_ sid: String) -> Bool {
        !sid.isEmpty && !sid.contains("/") && !sid.hasPrefix(".")
    }

    public func read() -> [String: HookRecord] {
        var out: [String: HookRecord] = [:]
        for file in JSONFile.files(in: directory) where file.pathExtension == "json" {
            let sid = file.deletingPathExtension().lastPathComponent
            guard Self.isValidSessionId(sid), let json = JSONFile.object(at: file) else { continue }
            guard let payload = json["payload"] as? [String: Any] else { continue }
            let event = (json["event"] as? String) ?? (payload["hook_event_name"] as? String) ?? ""
            let at = Date(timeIntervalSince1970: JSONFile.number(json["ts"]) ?? 0)

            let base = directory.appendingPathComponent(sid)
            let proc = (try? String(contentsOf: base.appendingPathExtension("proc"), encoding: .utf8))
                .map(Self.parseProc) ?? (pid: nil, tty: nil)
            let turn = (try? String(contentsOf: base.appendingPathExtension("turn"), encoding: .utf8))
                .flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
                .map { Date(timeIntervalSince1970: $0) }

            out[sid] = HookRecord(sessionId: sid, event: event, at: at, payload: payload,
                                  pid: proc.pid, tty: proc.tty, turnStart: turn)
        }
        return out
    }

    /// Parses `"<pid> <tty>"`; a tty of `??` (no terminal) is ignored.
    public static func parseProc(_ text: String) -> (pid: Int32?, tty: String?) {
        let parts = text.split(whereSeparator: { $0 == " " || $0.isNewline }).map(String.init)
        let pid = parts.first.flatMap { Int32($0) }.flatMap { $0 > 0 ? $0 : nil }
        var tty: String?
        if parts.count > 1, !parts[1].isEmpty, parts[1] != "??", parts[1] != "-" {
            tty = parts[1].hasPrefix("/dev/") ? parts[1] : "/dev/" + parts[1]
        }
        return (pid, tty)
    }
}

/// Reads Claude Code's optional internal registry. Missing or changed formats yield an empty result.
public struct RegistryReader {
    public var directory: URL
    public init(directory: URL) { self.directory = directory }

    public func read() -> [String: RegistryEntry] {
        var out: [String: RegistryEntry] = [:]
        // Only `*.json`; the directory also holds `*.key` files that must be ignored.
        for file in JSONFile.files(in: directory) where file.pathExtension == "json" {
            guard let json = JSONFile.object(at: file),
                  let pid = JSONFile.number(json["pid"]).map({ Int32(truncatingIfNeeded: Int64($0)) }), pid > 0,
                  let sid = json["sessionId"] as? String, HookStateReader.isValidSessionId(sid) else { continue }
            if let kind = json["kind"] as? String, kind != "interactive" { continue }
            let ms = JSONFile.number(json["statusUpdatedAt"]) ?? JSONFile.number(json["updatedAt"])
                ?? JSONFile.number(json["startedAt"]) ?? 0
            let name = (json["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            out[sid] = RegistryEntry(sessionId: sid, pid: pid, name: name, cwd: json["cwd"] as? String,
                                     status: (json["status"] as? String).flatMap(SessionStatus.init(registryValue:)),
                                     at: Date(timeIntervalSince1970: ms / 1000))
        }
        return out
    }
}

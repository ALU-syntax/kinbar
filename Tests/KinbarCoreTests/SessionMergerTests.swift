import XCTest
@testable import KinbarCore

final class SessionMergerTests: XCTestCase {
    func testMergeFixtures() {
        let merger = SessionMerger(processes: FakeProcesses(alive: [101, 102, 103, 104, 105], ttys: [105: "/dev/ttys009"]))
        let sessions = merger.merge(hooks: HookStateReader(directory: Fixtures.state).read(),
                                    registry: RegistryReader(directory: Fixtures.sessions).read(),
                                    now: Fixtures.now)
        let byId = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })

        XCTAssertNil(byId["cccc-dead"], "dead PID is dropped")
        XCTAssertNil(byId["iiii-background"], "non-interactive registry entries are ignored")

        let working = byId["aaaa-working"]!
        XCTAssertEqual(working.status, .working)
        XCTAssertEqual(working.activity, "Edit OrderController.php")
        XCTAssertEqual(working.name, "shop-api-c3", "registry name wins")
        XCTAssertEqual(working.tty, "/dev/ttys004")
        XCTAssertEqual(working.since, Date(timeIntervalSince1970: 1_795_799_900), "working duration starts at the turn")

        let permission = byId["bbbb-permission"]!
        XCTAssertEqual(permission.status, .waiting)
        XCTAssertEqual(permission.activity, "Permission: Run feature tests")
        XCTAssertEqual(permission.name, "blog", "falls back to the cwd folder")

        let esc = byId["ffff-esc"]!
        XCTAssertEqual(esc.status, .idle, "newer registry status wins (Esc without Stop)")
        XCTAssertNil(esc.activity)
        XCTAssertEqual(esc.since, Date(timeIntervalSince1970: 1_795_800_005))

        let notified = byId["eeee-idle-notification"]!
        XCTAssertEqual(notified.status, .idle, "idle_prompt notification does not make it waiting")

        let registryOnly = byId["hhhh-registry-only"]!
        XCTAssertEqual(registryOnly.status, .waiting)
        XCTAssertEqual(registryOnly.name, "registry-only")
        XCTAssertEqual(registryOnly.tty, "/dev/ttys009", "tty from the process table")

        XCTAssertEqual(sessions.map(\.name), sessions.map(\.name).sorted { $0.localizedStandardCompare($1) == .orderedAscending })
    }

    func testRegistryOnlySlightlyNewerDoesNotOverride() {
        let merger = SessionMerger(processes: FakeProcesses(alive: [42]))
        let reg = RegistryEntry(sessionId: "s1", pid: 42, status: .idle, at: Date(timeIntervalSince1970: 1001))
        let s = merger.merge(hooks: ["s1": hook("s1", "UserPromptSubmit", at: 1000)], registry: ["s1": reg],
                             now: Date(timeIntervalSince1970: 1002))
        XCTAssertEqual(s.first?.status, .working)
        XCTAssertEqual(s.first?.activity, "Thinking…")
    }

    func testRegistryNewerWithSameStatusKeepsActivity() {
        let merger = SessionMerger(processes: FakeProcesses(alive: [42]))
        let reg = RegistryEntry(sessionId: "s1", pid: 42, status: .working, at: Date(timeIntervalSince1970: 1010))
        let h = hook("s1", "PreToolUse", at: 1000, ["tool_name": "Read", "tool_input": ["file_path": "/a/b.txt"]])
        let s = merger.merge(hooks: ["s1": h], registry: ["s1": reg], now: Date(timeIntervalSince1970: 1011))
        XCTAssertEqual(s.first?.activity, "Read b.txt")
    }

    func testWithoutPidStaleSessionsAreDropped() {
        let merger = SessionMerger(processes: FakeProcesses(alive: []))
        let h = hook("s1", "Stop", at: 1000, pid: nil)
        XCTAssertEqual(merger.merge(hooks: ["s1": h], registry: [:], now: Date(timeIntervalSince1970: 1000 + 3600)).count, 1)
        XCTAssertEqual(merger.merge(hooks: ["s1": h], registry: [:], now: Date(timeIntervalSince1970: 1000 + 7 * 3600)).count, 0)
    }

    func testHookPidPreferredOverRegistry() {
        let merger = SessionMerger(processes: FakeProcesses(alive: [42]))
        let reg = RegistryEntry(sessionId: "s1", pid: 77, at: Date(timeIntervalSince1970: 0))
        let s = merger.merge(hooks: ["s1": hook("s1", "Stop", pid: 42)], registry: ["s1": reg])
        XCTAssertEqual(s.first?.pid, 42)
    }

    func testIdleSinceIsLastEvent() {
        let merger = SessionMerger(processes: FakeProcesses(alive: [42]))
        let s = merger.merge(hooks: ["s1": hook("s1", "Stop", at: 1234, turn: 1000)], registry: [:])
        XCTAssertEqual(s.first?.since, Date(timeIntervalSince1970: 1234))
    }
}

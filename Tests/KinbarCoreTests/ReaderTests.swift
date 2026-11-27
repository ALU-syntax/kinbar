import XCTest
@testable import KinbarCore

final class ReaderTests: XCTestCase {
    func testHookReaderSkipsBrokenHiddenAndInvalidFiles() {
        let hooks = HookStateReader(directory: Fixtures.state).read()
        XCTAssertEqual(Set(hooks.keys),
                       ["aaaa-working", "bbbb-permission", "cccc-dead", "eeee-idle-notification", "ffff-esc"])
        let a = hooks["aaaa-working"]!
        XCTAssertEqual(a.event, "PreToolUse")
        XCTAssertEqual(a.pid, 101)
        XCTAssertEqual(a.tty, "/dev/ttys004")
        XCTAssertEqual(a.turnStart, Date(timeIntervalSince1970: 1_795_799_900))
        XCTAssertEqual(a.at, Date(timeIntervalSince1970: 1_795_800_000))
        XCTAssertEqual(hooks["eeee-idle-notification"]?.tty, nil, "'??' means no terminal")
        XCTAssertNil(hooks["bbbb-permission"]?.turnStart)
    }

    func testMissingDirectoriesYieldNothing() {
        let nowhere = URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)")
        XCTAssertTrue(HookStateReader(directory: nowhere).read().isEmpty)
        XCTAssertTrue(RegistryReader(directory: nowhere).read().isEmpty)
    }

    func testParseProc() {
        XCTAssertEqual(HookStateReader.parseProc("123 ttys001\n").pid, 123)
        XCTAssertEqual(HookStateReader.parseProc("123 ttys001\n").tty, "/dev/ttys001")
        XCTAssertNil(HookStateReader.parseProc("123 ??").tty)
        XCTAssertNil(HookStateReader.parseProc("123").tty)
        XCTAssertNil(HookStateReader.parseProc("abc ttys001").pid)
        XCTAssertNil(HookStateReader.parseProc("").pid)
    }

    func testSessionIdValidation() {
        XCTAssertTrue(HookStateReader.isValidSessionId("be8f5599-483f"))
        XCTAssertFalse(HookStateReader.isValidSessionId(""))
        XCTAssertFalse(HookStateReader.isValidSessionId("../etc"))
        XCTAssertFalse(HookStateReader.isValidSessionId(".hidden"))
    }

    func testRegistryReaderIgnoresKeysNonInteractiveAndGarbage() {
        let reg = RegistryReader(directory: Fixtures.sessions).read()
        XCTAssertEqual(Set(reg.keys), ["ffff-esc", "aaaa-working", "hhhh-registry-only"])
        XCTAssertEqual(reg["aaaa-working"]?.name, "shop-api-c3")
        XCTAssertEqual(reg["aaaa-working"]?.status, .working)
        XCTAssertEqual(reg["hhhh-registry-only"]?.status, .waiting)
        XCTAssertNil(reg["hhhh-registry-only"]?.name)
        XCTAssertEqual(reg["ffff-esc"]?.at, Date(timeIntervalSince1970: 1_795_800_005))
    }

    func testRegistryStatusMapping() {
        XCTAssertEqual(SessionStatus(registryValue: "busy"), .working)
        XCTAssertEqual(SessionStatus(registryValue: "idle"), .idle)
        XCTAssertEqual(SessionStatus(registryValue: "waiting"), .waiting)
        XCTAssertEqual(SessionStatus(registryValue: "blocked"), .waiting)
        XCTAssertNil(SessionStatus(registryValue: "something-new"))
    }
}

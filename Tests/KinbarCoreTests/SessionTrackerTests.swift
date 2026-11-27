import XCTest
@testable import KinbarCore

final class SessionTrackerTests: XCTestCase {
    func session(_ id: String, _ status: SessionStatus) -> Session {
        Session(id: id, pid: 1, name: id, cwd: "", status: status, since: Date(), activity: nil, tty: nil)
    }

    func testWorkingToIdleIsUnseenDone() {
        let t = SessionTracker()
        XCTAssertTrue(t.update([session("a", .working)]).isEmpty)
        let c = t.update([session("a", .idle)])
        XCTAssertEqual(c.finished, ["a"])
        XCTAssertTrue(t.isUnseenDone("a"))
        // Staying idle does not re-trigger.
        XCTAssertTrue(t.update([session("a", .idle)]).isEmpty)
        XCTAssertTrue(t.isUnseenDone("a"))
    }

    func testFirstSightingIdleIsNotDone() {
        let t = SessionTracker()
        XCTAssertTrue(t.update([session("a", .idle)]).isEmpty)
        XCTAssertFalse(t.isUnseenDone("a"))
    }

    func testDoneClearsWhenWorkingAgainOrSeen() {
        let t = SessionTracker()
        t.update([session("a", .working), session("b", .working)])
        t.update([session("a", .idle), session("b", .idle)])
        t.update([session("a", .working), session("b", .idle)])
        XCTAssertFalse(t.isUnseenDone("a"))
        XCTAssertTrue(t.isUnseenDone("b"))
        t.markSeen("b")
        XCTAssertFalse(t.isUnseenDone("b"))
    }

    func testMarkAllSeenAndRemovedSessions() {
        let t = SessionTracker()
        t.update([session("a", .working), session("b", .working)])
        t.update([session("a", .idle), session("b", .idle)])
        t.update([session("a", .idle)])
        XCTAssertEqual(t.unseenDone, ["a"], "gone sessions are forgotten")
        t.markAllSeen()
        XCTAssertTrue(t.unseenDone.isEmpty)
    }

    func testNeedsInputTransitions() {
        let t = SessionTracker()
        XCTAssertTrue(t.update([session("a", .waiting)]).isEmpty, "first sighting does not flash")
        XCTAssertTrue(t.update([session("a", .waiting)]).isEmpty)
        t.update([session("a", .working)])
        XCTAssertEqual(t.update([session("a", .waiting)]).needsInput, ["a"])
        XCTAssertEqual(t.update([session("a", .error)]).needsInput, ["a"])
    }

    func testDisplayStateAndSummary() {
        XCTAssertEqual(DisplayState(status: .idle, unseenDone: true), .done)
        XCTAssertEqual(DisplayState(status: .idle, unseenDone: false).pose, .sleeping)
        XCTAssertEqual(SessionSummary(states: []).pose, .empty)
        XCTAssertEqual(SessionSummary(states: [.idle]).pose, .sleeping)
        XCTAssertEqual(SessionSummary(states: [.working, .idle]).pose, .working)
        XCTAssertEqual(SessionSummary(states: [.working, .done]).pose, .done)
        XCTAssertEqual(SessionSummary(states: [.done, .error]).pose, .error)
        XCTAssertEqual(SessionSummary(states: [.error, .waiting, .working]).pose, .waiting)
        let s = SessionSummary(states: [.working, .working, .waiting, .error, .done, .idle])
        XCTAssertEqual(s.countText, "2 !2 ✓1")
        XCTAssertEqual(SessionSummary(states: [.idle]).countText, "")
    }

    func testShortDuration() {
        XCTAssertEqual(ShortDuration.format(-3), "0s")
        XCTAssertEqual(ShortDuration.format(42), "42s")
        XCTAssertEqual(ShortDuration.format(7 * 60 + 5), "7m")
        XCTAssertEqual(ShortDuration.format(3600 + 5 * 60), "1h05m")
    }
}

import XCTest
@testable import KinbarCore

final class HookEventTests: XCTestCase {
    func interpret(_ event: String, _ payload: [String: Any] = [:]) -> Interpretation? {
        HookEvent.interpret(event: event, payload: payload)
    }

    func testWorkingEvents() {
        XCTAssertEqual(interpret("UserPromptSubmit"), Interpretation(.working, "Thinking…"))
        XCTAssertEqual(interpret("PostToolUse"), Interpretation(.working, "Thinking…"))
        XCTAssertEqual(interpret("PostToolUseFailure"), Interpretation(.working, "Thinking…"))
        XCTAssertEqual(interpret("PreToolUse", ["tool_name": "Read", "tool_input": ["file_path": "/a/x.txt"]]),
                       Interpretation(.working, "Read x.txt"))
    }

    func testPermissionRequest() {
        let r = interpret("PermissionRequest", ["tool_name": "Bash",
                                                "tool_input": ["command": "x", "description": "Run feature tests"]])
        XCTAssertEqual(r, Interpretation(.waiting, "Permission: Run feature tests"))
    }

    func testPermissionNotification() {
        XCTAssertEqual(interpret("Notification", ["notification_type": "permission_prompt",
                                                  "message": "Claude needs your permission to use Bash"])?.status, .waiting)
        // Older payloads without notification_type still match on the message.
        XCTAssertEqual(interpret("Notification", ["message": "Claude needs your permission"])?.status, .waiting)
        XCTAssertEqual(interpret("Notification", ["notification_type": "permission_prompt"]),
                       Interpretation(.waiting, "Needs permission"))
    }

    func testOtherNotificationsDoNotChangeStatus() {
        XCTAssertNil(interpret("Notification", ["notification_type": "idle_prompt",
                                                "message": "Claude is waiting for your input"]))
        XCTAssertNil(interpret("Notification", [:]))
    }

    func testStopAndStart() {
        XCTAssertEqual(interpret("Stop"), Interpretation(.idle))
        XCTAssertEqual(interpret("SessionStart", ["source": "startup"]), Interpretation(.idle))
    }

    func testStopFailureIsTolerant() {
        XCTAssertEqual(interpret("StopFailure", ["error": "rate_limit"]), Interpretation(.error, "Error: rate_limit"))
        XCTAssertEqual(interpret("StopFailure", ["error": ["message": "boom"]])?.activity, "Error: boom")
        XCTAssertEqual(interpret("StopFailure", ["error_details": "429 Too Many Requests"])?.activity,
                       "Error: 429 Too Many Requests")
        XCTAssertEqual(interpret("StopFailure")?.activity, "Error: failed")
    }

    func testUnknownEvent() {
        XCTAssertNil(interpret("SubagentStop"))
        XCTAssertNil(interpret(""))
    }
}

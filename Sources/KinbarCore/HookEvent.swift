import Foundation

/// The result of interpreting one hook event: a new status and an optional activity label.
public struct Interpretation: Equatable, Sendable {
    public var status: SessionStatus
    public var activity: String?
    public init(_ status: SessionStatus, _ activity: String? = nil) {
        self.status = status; self.activity = activity
    }
}

/// Maps Claude Code hook events to session status.
public enum HookEvent {
    /// Events the Kinbar hook subscribes to.
    public static let subscribed = [
        "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "PermissionRequest",
        "Notification", "Stop", "StopFailure", "SessionStart", "SessionEnd",
    ]

    public static var thinking: String { L("activity.thinking", "Thinking…") }

    /// Returns `nil` for events that do not change the status (e.g. an `idle_prompt` notification).
    public static func interpret(event: String, payload: [String: Any]) -> Interpretation? {
        let tool = payload["tool_name"] as? String ?? ""
        let input = payload["tool_input"] as? [String: Any] ?? [:]
        switch event {
        case "UserPromptSubmit", "PostToolUse", "PostToolUseFailure":
            return Interpretation(.working, thinking)
        case "PreToolUse":
            return Interpretation(.working, ActivityLabel.describe(tool: tool, input: input))
        case "PermissionRequest":
            return Interpretation(.waiting, ActivityLabel.shorten(L("activity.permission", "Permission: %@",
                                                                  ActivityLabel.describe(tool: tool, input: input))))
        case "Notification":
            let type = payload["notification_type"] as? String ?? ""
            let message = payload["message"] as? String ?? ""
            guard type == "permission_prompt" || message.localizedCaseInsensitiveContains("permission") else {
                return nil
            }
            return Interpretation(.waiting, ActivityLabel.shorten(message.isEmpty ? L("activity.needsPermission", "Needs permission") : message))
        case "Stop", "SessionStart":
            return Interpretation(.idle)
        case "StopFailure":
            // `error` is documented as a string label (e.g. "rate_limit"); be tolerant of other shapes.
            let error: String
            switch payload["error"] {
            case let s as String where !s.isEmpty: error = s
            case let d as [String: Any]: error = (d["message"] as? String) ?? (d["type"] as? String) ?? L("activity.failed", "failed")
            default: error = (payload["error_details"] as? String) ?? L("activity.failed", "failed")
            }
            return Interpretation(.error, ActivityLabel.shorten(L("activity.error", "Error: %@", error)))
        default:
            return nil
        }
    }
}

import KinbarCore

/// User-visible strings, in one place so they can be localized.
enum Strings {
    static let appTagline = "Kinbar — pixel pets that keep an eye on your Claude Code sessions"
    static let noSessions = "No active Claude Code sessions"
    static let quit = "Quit Kinbar"
    static let clearDone = "Mark all as seen"
    static let avatar = "Avatar"

    static func status(_ state: DisplayState) -> String {
        switch state {
        case .working: return "Working…"
        case .waiting: return "Needs input"
        case .error: return "Error"
        case .done: return "Done"
        case .idle: return "Idle"
        }
    }

    static func icon(_ state: DisplayState) -> String {
        switch state {
        case .working: return "⏳"
        case .waiting, .error: return "❗"
        case .done: return "✅"
        case .idle: return "💤"
        }
    }
}

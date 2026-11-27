import Foundation

/// Turns a tool call into a short label suitable for a Touch Bar card.
public enum ActivityLabel {
    public static let maxLength = 30

    public static func describe(tool: String, input: [String: Any]) -> String {
        func string(_ key: String) -> String { (input[key] as? String) ?? "" }
        func basename(_ key: String) -> String {
            let path = string(key)
            return path.split(separator: "/").last.map(String.init) ?? path
        }

        let text: String
        switch tool {
        case "Bash":
            let description = string("description")
            text = description.isEmpty ? "$ " + string("command") : description
        case "Read": text = "Read " + basename("file_path")
        case "Edit", "MultiEdit": text = "Edit " + basename("file_path")
        case "Write": text = "Write " + basename("file_path")
        case "NotebookEdit": text = "Edit " + basename("notebook_path")
        case "Grep": text = "Search \"\(string("pattern"))\""
        case "Glob": text = "Search " + string("pattern")
        case "WebFetch": text = "Open " + (URL(string: string("url"))?.host ?? "web page")
        case "WebSearch": text = "Web: " + string("query")
        case "Agent", "Task": text = "Agent: " + string("description")
        case "TodoWrite", "TaskCreate", "TaskUpdate": text = "Update todos"
        case "Skill": text = "Skill " + string("skill")
        case "AskUserQuestion": text = "Asking you"
        default:
            if tool.hasPrefix("mcp__") {
                let parts = tool.components(separatedBy: "__")
                text = parts.count >= 3 ? "\(parts[1]) · \(parts[2...].joined(separator: "__"))" : tool
            } else {
                text = tool
            }
        }
        return shorten(text)
    }

    /// First line only, trimmed, cut to `max` characters with a trailing ellipsis.
    public static func shorten(_ text: String, max: Int = maxLength) -> String {
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let clean = firstLine.trimmingCharacters(in: .whitespaces)
        return clean.count > max ? String(clean.prefix(max - 1)) + "…" : clean
    }
}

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
        case "Read": text = L("activity.read", "Read %@", basename("file_path"))
        case "Edit", "MultiEdit": text = L("activity.edit", "Edit %@", basename("file_path"))
        case "Write": text = L("activity.write", "Write %@", basename("file_path"))
        case "NotebookEdit": text = L("activity.edit", "Edit %@", basename("notebook_path"))
        case "Grep": text = L("activity.searchText", "Search \"%@\"", string("pattern"))
        case "Glob": text = L("activity.searchFiles", "Search %@", string("pattern"))
        case "WebFetch": text = L("activity.open", "Open %@", URL(string: string("url"))?.host ?? L("activity.webPage", "web page"))
        case "WebSearch": text = L("activity.webSearch", "Web: %@", string("query"))
        case "Agent", "Task": text = L("activity.agent", "Agent: %@", string("description"))
        case "TodoWrite", "TaskCreate", "TaskUpdate": text = L("activity.todos", "Update todos")
        case "Skill": text = L("activity.skill", "Skill %@", string("skill"))
        case "AskUserQuestion": text = L("activity.asking", "Asking you")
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

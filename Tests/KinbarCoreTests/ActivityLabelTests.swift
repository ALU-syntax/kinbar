import XCTest
@testable import KinbarCore

final class ActivityLabelTests: XCTestCase {
    func label(_ tool: String, _ input: [String: Any] = [:]) -> String {
        ActivityLabel.describe(tool: tool, input: input)
    }

    func testToolLabels() {
        XCTAssertEqual(label("Bash", ["command": "npm test", "description": "Run unit tests"]), "Run unit tests")
        XCTAssertEqual(label("Bash", ["command": "ls -la"]), "$ ls -la")
        XCTAssertEqual(label("Read", ["file_path": "/a/b/Package.swift"]), "Read Package.swift")
        XCTAssertEqual(label("Edit", ["file_path": "/x/OrderController.php"]), "Edit OrderController.php")
        XCTAssertEqual(label("MultiEdit", ["file_path": "/x/a.swift"]), "Edit a.swift")
        XCTAssertEqual(label("Write", ["file_path": "/x/b.md"]), "Write b.md")
        XCTAssertEqual(label("NotebookEdit", ["notebook_path": "/n/analysis.ipynb"]), "Edit analysis.ipynb")
        XCTAssertEqual(label("Grep", ["pattern": "TODO"]), "Search \"TODO\"")
        XCTAssertEqual(label("Glob", ["pattern": "**/*.swift"]), "Search **/*.swift")
        XCTAssertEqual(label("WebFetch", ["url": "https://example.com/page"]), "Open example.com")
        XCTAssertEqual(label("WebSearch", ["query": "swift lipo"]), "Web: swift lipo")
        XCTAssertEqual(label("Agent", ["description": "Find usages"]), "Agent: Find usages")
        XCTAssertEqual(label("Task", ["description": "Plan"]), "Agent: Plan")
        XCTAssertEqual(label("TodoWrite"), "Update todos")
        XCTAssertEqual(label("TaskCreate"), "Update todos")
        XCTAssertEqual(label("TaskUpdate"), "Update todos")
        XCTAssertEqual(label("Skill", ["skill": "pdf"]), "Skill pdf")
        XCTAssertEqual(label("AskUserQuestion"), "Asking you")
        XCTAssertEqual(label("mcp__github__create_issue"), "github · create_issue")
        XCTAssertEqual(label("SomethingNew"), "SomethingNew")
    }

    func testShortenTakesFirstLineAndTruncates() {
        XCTAssertEqual(ActivityLabel.shorten("first line\nsecond"), "first line")
        let long = String(repeating: "a", count: 40)
        let short = ActivityLabel.shorten(long)
        XCTAssertEqual(short.count, ActivityLabel.maxLength)
        XCTAssertTrue(short.hasSuffix("…"))
        XCTAssertEqual(ActivityLabel.shorten(String(repeating: "b", count: 30)).count, 30)
        XCTAssertEqual(label("Bash", ["command": "echo 1\necho 2"]), "$ echo 1")
    }

    func testMissingInputDoesNotCrash() {
        XCTAssertEqual(label("Read"), "Read", "trailing space is trimmed")
        XCTAssertEqual(label("WebFetch", ["url": 12]), "Open web page")
    }
}

import XCTest
@testable import KinbarCore

/// Checks the Claude Code plugin shipped in this repo (manifests + hook script).
final class PluginTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func json(_ path: String) throws -> [String: Any] {
        let data = try Data(contentsOf: Self.repo.appendingPathComponent(path))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any], path)
    }

    func testHooksJsonSubscribesToEveryEventWithTheScript() throws {
        let hooks = try XCTUnwrap(try json("hooks/hooks.json")["hooks"] as? [String: Any])
        XCTAssertEqual(Set(hooks.keys), Set(HookEvent.subscribed))
        for (event, groups) in hooks {
            let commands = (groups as? [[String: Any]])?.flatMap { ($0["hooks"] as? [[String: Any]]) ?? [] } ?? []
            XCTAssertEqual(commands.count, 1, event)
            XCTAssertEqual(commands.first?["type"] as? String, "command", event)
            XCTAssertTrue((commands.first?["command"] as? String)?.contains("${CLAUDE_PLUGIN_ROOT}") == true, event)
        }
    }

    func testPluginAndMarketplaceAgree() throws {
        let plugin = try json(".claude-plugin/plugin.json")
        let market = try json(".claude-plugin/marketplace.json")
        XCTAssertEqual(plugin["name"] as? String, "kinbar")
        XCTAssertNotNil((market["owner"] as? [String: Any])?["name"])
        let entries = try XCTUnwrap(market["plugins"] as? [[String: Any]])
        XCTAssertEqual(entries.first?["name"] as? String, plugin["name"] as? String)
        XCTAssertEqual(entries.first?["source"] as? String, "./")
        XCTAssertEqual(entries.first?["version"] as? String, plugin["version"] as? String)
    }

    func testHookScriptIsExecutable() {
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: Self.repo.appendingPathComponent("hooks/kinbar-hook").path))
    }

    func testHookScriptSuite() throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [Self.repo.appendingPathComponent("scripts/test-hook.sh").path]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = out
        try p.run()
        let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0, text)
    }
}

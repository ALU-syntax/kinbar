import XCTest
@testable import KinbarCore

final class PluginSetupTests: XCTestCase {
    var home: URL!

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("kinbar-home-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".claude/plugins"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    func write(_ text: String, to path: String) throws {
        let url = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testState() {
        XCTAssertEqual(PluginSetup.state(hasHookData: true, pluginInstalled: false), .active)
        XCTAssertEqual(PluginSetup.state(hasHookData: false, pluginInstalled: true), .installedWaiting)
        XCTAssertEqual(PluginSetup.state(hasHookData: false, pluginInstalled: false), .missing)
    }

    func testNotInstalledInAnEmptyHome() {
        XCTAssertFalse(PluginSetup.isInstalled(home: home))
    }

    func testInstalledFromInstalledPluginsJson() throws {
        try write(#"{"version":2,"plugins":{"kinbar@kinbar":[{"scope":"user","version":"0.1.0"}]}}"#,
                  to: ".claude/plugins/installed_plugins.json")
        XCTAssertTrue(PluginSetup.isInstalled(home: home))
    }

    func testOtherPluginsDoNotCount() throws {
        try write(#"{"version":2,"plugins":{"kinbarish@x":[],"pdf@official":[]}}"#, to: ".claude/plugins/installed_plugins.json")
        XCTAssertFalse(PluginSetup.isInstalled(home: home))
    }

    func testInstalledFromCacheFolderEvenWithCorruptJson() throws {
        try write("{ broken", to: ".claude/plugins/installed_plugins.json")
        XCTAssertFalse(PluginSetup.isInstalled(home: home))
        try write("{}", to: ".claude/plugins/cache/some-marketplace/kinbar/0.1.0/hooks/hooks.json")
        XCTAssertTrue(PluginSetup.isInstalled(home: home))
    }

    func testFindClaude() {
        let expected = home.path + "/.local/bin/claude"
        XCTAssertEqual(PluginSetup.findClaude(home: home, isExecutable: { $0 == expected }), expected)
        XCTAssertEqual(PluginSetup.findClaude(home: home, isExecutable: { $0 == "/opt/homebrew/bin/claude" }),
                       "/opt/homebrew/bin/claude")
        XCTAssertNil(PluginSetup.findClaude(home: home, isExecutable: { _ in false }))
    }

    func testSlashCommandsMatchTheReadme() throws {
        XCTAssertEqual(PluginSetup.slashCommands, "/plugin marketplace add ALU-syntax/kinbar\n/plugin install kinbar@kinbar")
        let readme = try String(contentsOf: PluginTests.repo.appendingPathComponent("README.md"), encoding: .utf8)
        XCTAssertTrue(readme.contains(PluginSetup.slashCommands))
    }

    // MARK: Installing

    let claude = "/Users/dev/.local/bin/claude"
    var addKey: String { "\(claude) plugin marketplace add ALU-syntax/kinbar" }
    var installKey: String { "\(claude) plugin install kinbar@kinbar --scope user" }

    func testInstallRunsBothStepsInOrder() {
        let runner = FakeRunner()
        runner.responses[addKey] = runner.ok("Added marketplace: kinbar")
        runner.responses[installKey] = runner.ok("✓ Installed kinbar")
        let result = PluginSetup.install(claude: claude, runner: runner)
        XCTAssertTrue(result.succeeded)
        XCTAssertEqual(runner.calls, [addKey, installKey])
        XCTAssertTrue(result.log.contains("Installed kinbar"))
    }

    func testExistingMarketplaceDoesNotFailTheInstall() {
        let runner = FakeRunner()
        runner.responses[addKey] = CommandResult(status: 1, output: "Marketplace 'kinbar' is already installed")
        runner.responses[installKey] = runner.ok("✓ Installed kinbar")
        XCTAssertTrue(PluginSetup.install(claude: claude, runner: runner).succeeded)
    }

    func testFailedInstallReportsTheLog() {
        let runner = FakeRunner()
        runner.responses[addKey] = runner.ok()
        runner.responses[installKey] = CommandResult(status: 1, output: "Plugin not found")
        let result = PluginSetup.install(claude: claude, runner: runner)
        XCTAssertFalse(result.succeeded)
        XCTAssertTrue(result.log.contains("Plugin not found"))
        XCTAssertTrue(result.log.contains("(exit 1)"))
    }

    func testTimeoutCountsAsFailure() {
        let runner = FakeRunner()   // no responses: run returns nil
        let result = PluginSetup.install(claude: claude, runner: runner)
        XCTAssertFalse(result.succeeded)
        XCTAssertTrue(result.log.contains("timed out"))
    }

    // MARK: Store

    func testStoreReportsHookData() throws {
        let store = SessionStore(home: home, processes: FakeProcesses(alive: []))
        store.refresh()
        XCTAssertFalse(store.hasHookData)
        XCTAssertEqual(store.pluginSetupState(), .missing)

        try write("{}", to: ".claude/plugins/cache/kinbar/kinbar/0.1.0/hooks/hooks.json")
        XCTAssertEqual(store.pluginSetupState(), .installedWaiting)

        try write(#"{"ts":1,"event":"Stop","payload":{"session_id":"abc"}}"#, to: ".claude/kinbar/abc.json")
        store.refresh()
        XCTAssertTrue(store.hasHookData)
        XCTAssertEqual(store.pluginSetupState(), .active)
    }

    func testToolPathIncludesCommonLocations() {
        let path = ProcessCommandRunner.toolPath(home: "/Users/dev")
        for dir in ["/Users/dev/.local/bin", "/opt/homebrew/bin", "/usr/bin"] {
            XCTAssertTrue(path.split(separator: ":").contains(Substring(dir)), dir)
        }
        XCTAssertEqual(path.split(separator: ":").count, Set(path.split(separator: ":")).count, "no duplicates")
    }
}

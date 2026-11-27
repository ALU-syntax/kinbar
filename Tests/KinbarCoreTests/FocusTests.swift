import XCTest
@testable import KinbarCore

/// Records commands and answers them from a table keyed by "<executable> <args…>".
final class FakeRunner: CommandRunning {
    var responses: [String: CommandResult] = [:]
    var calls: [String] = []
    func run(_ executable: String, _ arguments: [String], timeout: TimeInterval) -> CommandResult? {
        let key = ([executable] + arguments).joined(separator: " ")
        calls.append(key)
        if let r = responses[key] { return r }
        // AppleScript: answer by matching the TTY inside the script.
        if executable == "/usr/bin/osascript", let script = arguments.last {
            for (k, v) in responses where k.hasPrefix("osascript:") && script.contains(String(k.dropFirst(10))) { return v }
            return CommandResult(status: 0, output: "miss\n")
        }
        return nil
    }
    func ok(_ output: String = "") -> CommandResult { CommandResult(status: 0, output: output) }
}

final class FakeEnvironment: FocusEnvironment {
    var runningBundleIdentifiers: Set<String> = []
    var executables: Set<String> = []
    var parents: [Int32: Int32] = [:]
    var paths: [Int32: String] = [:]
    var ttys: [Int32: String] = [:]
    var activated: [String] = []
    func isExecutable(_ path: String) -> Bool { executables.contains(path) }
    func activateApp(bundleIdentifier: String) -> Bool { activated.append(bundleIdentifier); return true }
    func activateApp(bundlePath: String) -> Bool { activated.append(bundlePath); return true }
    func parentPid(of pid: Int32) -> Int32? { parents[pid] }
    func executablePath(of pid: Int32) -> String? { paths[pid] }
    func tty(of pid: Int32) -> String? { ttys[pid] }
}

final class FocusTests: XCTestCase {
    let runner = FakeRunner()
    let env = FakeEnvironment()
    let chain = TerminalFocusChain()

    func focus(_ tty: String, pid: Int32? = nil) -> String? {
        chain.focus(FocusTarget(tty: tty, pid: pid), runner: runner, environment: env)
    }

    // MARK: Parsers

    func testParseWezTermPanes() {
        let json = """
        [{"window_id":0,"tab_id":0,"pane_id":0,"workspace":"default","title":"zsh","cwd":"file:///Users/dev",
          "tty_name":"/dev/ttys003","is_active":true},
         {"window_id":0,"tab_id":1,"pane_id":7,"tty_name":"/dev/ttys008"},
         {"window_id":1,"tab_id":2,"pane_id":9}]
        """
        XCTAssertEqual(WezTermFocuser.parsePanes(json), [.init(paneId: 0, tty: "/dev/ttys003"), .init(paneId: 7, tty: "/dev/ttys008")])
        XCTAssertEqual(WezTermFocuser.parsePanes("garbage"), [])
    }

    func testParseKittyWindows() {
        let json = """
        [{"id":1,"is_focused":true,"tabs":[
          {"id":1,"windows":[{"id":1,"pid":500,"cwd":"/x","cmdline":["/bin/zsh"],
                              "foreground_processes":[{"pid":501,"cmdline":["claude"]}]}]},
          {"id":2,"windows":[{"id":3,"pid":600},{"title":"no id"}]}]}]
        """
        XCTAssertEqual(KittyFocuser.parseWindows(json), [.init(id: 1, pids: [500, 501]), .init(id: 3, pids: [600])])
        XCTAssertEqual(KittyFocuser.parseWindows("[]"), [])
    }

    func testParseTmux() {
        let panes = "/dev/ttys010\twork\twork:1.0\n/dev/ttys011\twork\twork:2.1\nbad line\n"
        XCTAssertEqual(TmuxFocuser.parsePanes(panes), [.init(tty: "/dev/ttys010", session: "work", target: "work:1.0"),
                                                       .init(tty: "/dev/ttys011", session: "work", target: "work:2.1")])
        XCTAssertEqual(TmuxFocuser.parseClients("/dev/ttys002\twork\t4242\n"), [.init(tty: "/dev/ttys002", session: "work", pid: 4242)])
    }

    func testAppBundlePathAndAncestors() {
        XCTAssertEqual(ProcessTree.appBundlePath(fromExecutable: "/Applications/WezTerm.app/Contents/MacOS/wezterm-gui"),
                       "/Applications/WezTerm.app")
        XCTAssertEqual(ProcessTree.appBundlePath(
            fromExecutable: "/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper.app/Contents/MacOS/Code Helper"),
            "/Applications/Visual Studio Code.app", "outermost bundle wins")
        XCTAssertNil(ProcessTree.appBundlePath(fromExecutable: "/bin/zsh"))
        let parents: [Int32: Int32] = [10: 9, 9: 5, 5: 1]
        XCTAssertEqual(ProcessTree.ancestors(of: 10, parent: { parents[$0] }), [10, 9, 5])
        XCTAssertEqual(ProcessTree.ancestors(of: 3, parent: { [3: 4, 4: 3][$0] }), [3, 4], "cycles stop")
    }

    func testCommandLocator() {
        XCTAssertEqual(CommandLocator.find("tmux", isExecutable: { $0 == "/usr/local/bin/tmux" }), "/usr/local/bin/tmux")
        XCTAssertEqual(CommandLocator.find("wezterm", extra: ["/Applications/WezTerm.app/Contents/MacOS/wezterm"],
                                           isExecutable: { $0.hasPrefix("/Applications") }),
                       "/Applications/WezTerm.app/Contents/MacOS/wezterm")
        XCTAssertNil(CommandLocator.find("kitty", isExecutable: { _ in false }))
    }

    func testScriptsEmbedTheTTY() {
        XCTAssertTrue(ITermFocuser.script(tty: "/dev/ttys004").contains("if tty of s is \"/dev/ttys004\""))
        XCTAssertTrue(TerminalAppFocuser.script(tty: "/dev/ttys004").contains("if tty of t is \"/dev/ttys004\""))
    }

    // MARK: Chain

    func testInvalidTTYIsRejectedBeforeAnyCommand() {
        XCTAssertNil(focus("/dev/ttys001\" then do shell script \"x"))
        XCTAssertNil(focus("ttys001"))
        XCTAssertTrue(runner.calls.isEmpty)
    }

    func testITermWins() {
        env.runningBundleIdentifiers = [ITermFocuser.bundleIdentifier, TerminalAppFocuser.bundleIdentifier]
        runner.responses["osascript:tell application \"iTerm2\""] = runner.ok("ok\n")
        XCTAssertEqual(focus("/dev/ttys004"), "iTerm2")
        XCTAssertEqual(runner.calls.count, 1)
    }

    func testFallsThroughToTerminalApp() {
        env.runningBundleIdentifiers = [ITermFocuser.bundleIdentifier, TerminalAppFocuser.bundleIdentifier]
        runner.responses["osascript:tell application \"Terminal\""] = runner.ok("ok")
        XCTAssertEqual(focus("/dev/ttys004"), "Terminal")
    }

    func testAppleScriptTerminalsAreSkippedWhenNotRunning() {
        XCTAssertNil(focus("/dev/ttys004"))
        XCTAssertFalse(runner.calls.contains { $0.hasPrefix("/usr/bin/osascript") })
    }

    func testWezTerm() {
        let cli = "/opt/homebrew/bin/wezterm"
        env.runningBundleIdentifiers = [WezTermFocuser.bundleIdentifier]
        env.executables = [cli]
        runner.responses["\(cli) cli list --format json"] = runner.ok(#"[{"pane_id":4,"tty_name":"/dev/ttys020"}]"#)
        runner.responses["\(cli) cli activate-pane --pane-id 4"] = runner.ok()
        XCTAssertEqual(focus("/dev/ttys020"), "WezTerm")
        XCTAssertEqual(env.activated, [WezTermFocuser.bundleIdentifier])
        XCTAssertNil(focus("/dev/ttys099"), "unknown pane")
    }

    func testKittyMatchesByForegroundPidOrTTY() {
        let cli = "/Applications/kitty.app/Contents/MacOS/kitty"
        env.runningBundleIdentifiers = [KittyFocuser.bundleIdentifier]
        env.executables = [cli]
        runner.responses["\(cli) @ ls"] = runner.ok(#"[{"tabs":[{"windows":[{"id":2,"pid":70},{"id":5,"pid":80,"foreground_processes":[{"pid":81}]}]}]}]"#)
        runner.responses["\(cli) @ focus-window --match id:5"] = runner.ok()
        runner.responses["\(cli) @ focus-window --match id:2"] = runner.ok()
        XCTAssertEqual(focus("/dev/ttys030", pid: 81), "kitty")
        XCTAssertTrue(runner.calls.contains("\(cli) @ focus-window --match id:5"))
        env.ttys[70] = "/dev/ttys031"
        XCTAssertEqual(focus("/dev/ttys031"), "kitty")
        XCTAssertTrue(runner.calls.contains("\(cli) @ focus-window --match id:2"))
    }

    func testTmuxSelectsPaneThenFocusesTheClientTerminal() {
        let tmux = "/opt/homebrew/bin/tmux"
        env.executables = [tmux]
        env.runningBundleIdentifiers = [ITermFocuser.bundleIdentifier]
        runner.responses["\(tmux) list-panes -a -F \(TmuxFocuser.paneFormat)"] = runner.ok("/dev/ttys040\tdev\tdev:2.1\n")
        runner.responses["\(tmux) select-window -t dev:2.1"] = runner.ok()
        runner.responses["\(tmux) select-pane -t dev:2.1"] = runner.ok()
        runner.responses["\(tmux) list-clients -F \(TmuxFocuser.clientFormat)"] = runner.ok("/dev/ttys002\tdev\t900\n/dev/ttys003\tother\t901\n")
        runner.responses["osascript:\"/dev/ttys002\""] = runner.ok("ok")
        XCTAssertEqual(focus("/dev/ttys040"), "tmux")
        XCTAssertTrue(runner.calls.contains("\(tmux) select-pane -t dev:2.1"))
        XCTAssertTrue(runner.calls.contains { $0.contains("osascript") && $0.contains("/dev/ttys002") },
                      "the client's terminal tab is focused")
        XCTAssertFalse(runner.calls.contains { $0.contains("/dev/ttys003") })
    }

    func testOwningAppFallback() {
        env.parents = [500: 400, 400: 300, 300: 1]
        env.paths = [500: "/Users/dev/.local/bin/claude", 400: "/bin/zsh",
                     300: "/Applications/Cursor.app/Contents/Frameworks/Cursor Helper.app/Contents/MacOS/Cursor Helper"]
        XCTAssertEqual(focus("/dev/ttys050", pid: 500), "app")
        XCTAssertEqual(env.activated, ["/Applications/Cursor.app"])
        XCTAssertNil(focus("/dev/ttys050"), "no pid, nothing to walk")
    }
}

import XCTest
@testable import KinbarCore

final class KinbarTests: XCTestCase {
    func testStateDirectoryIsUnderClaudeHome() {
        let home = URL(fileURLWithPath: "/Users/someone")
        XCTAssertEqual(Kinbar.stateDirectory(home: home).path, "/Users/someone/.claude/kinbar")
        XCTAssertEqual(Kinbar.registryDirectory(home: home).path, "/Users/someone/.claude/sessions")
    }

    func testNotificationNamesUseBundleIdentifier() {
        XCTAssertTrue(Kinbar.openNotification.hasPrefix(Kinbar.bundleIdentifier))
        XCTAssertTrue(Kinbar.closeNotification.hasPrefix(Kinbar.bundleIdentifier))
    }
}

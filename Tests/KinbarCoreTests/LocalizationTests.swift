import XCTest
@testable import KinbarCore

final class LocalizationTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let resources = repo.appendingPathComponent("Sources/Kinbar/Resources")

    func table(_ language: String) throws -> [String: String] {
        let url = Self.resources.appendingPathComponent("\(language).lproj/Localizable.strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        return try XCTUnwrap(plist as? [String: String], "\(language) table must parse")
    }

    func specifiers(_ s: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "%(@|d|ld|%)")
        return regex.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { (s as NSString).substring(with: $0.range) }
    }

    func testTablesHaveTheSameKeysAndFormats() throws {
        let en = try table("en"), id = try table("id")
        XCTAssertEqual(Set(en.keys), Set(id.keys))
        for (key, english) in en {
            XCTAssertEqual(specifiers(english), specifiers(id[key] ?? ""), key)
            XCTAssertFalse((id[key] ?? "").isEmpty, key)
        }
    }

    /// Every `L("key", …)` (Core) and `L10n.tr("key", …)` (app) must exist, with the same English text.
    func testEveryKeyUsedInCodeIsInTheTable() throws {
        let en = try table("en")
        let regex = try NSRegularExpression(pattern: #"\b(?:L|L10n\.tr)\("([a-zA-Z.]+)",\s*"((?:[^"\\]|\\.)*)""#)
        var used: [String: String] = [:]
        let sources = Self.repo.appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for m in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let key = (text as NSString).substring(with: m.range(at: 1))
                let english = (text as NSString).substring(with: m.range(at: 2)).replacingOccurrences(of: "\\\"", with: "\"")
                    .replacingOccurrences(of: "\\n", with: "\n")
                used[key] = english
            }
        }
        XCTAssertGreaterThan(used.count, 20)
        for (key, english) in used {
            XCTAssertEqual(en[key], english, "key \(key) is missing from en.lproj or has different English text")
        }
    }

    func testCoreRoutesStringsThroughTheLookup() {
        defer { KinbarLocalization.lookup = { _, english in english } }
        KinbarLocalization.lookup = { key, english in key == "activity.read" ? "Baca %@" : english }
        XCTAssertEqual(ActivityLabel.describe(tool: "Read", input: ["file_path": "/a/b.txt"]), "Baca b.txt")
        XCTAssertEqual(ActivityLabel.describe(tool: "Write", input: ["file_path": "/a/b.txt"]), "Write b.txt")
    }
}

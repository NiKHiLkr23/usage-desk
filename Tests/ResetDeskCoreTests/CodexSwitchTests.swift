import XCTest
@testable import ResetDeskCore

final class CodexSwitchTests: XCTestCase {
    func testRoundTripPreservesHistoryAndRefreshedLogin() throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let account = try AccountStorage(root: root).makeAccount(label: "B", chromeProfile: nil, expectedEmail: nil)
        let current = root.appendingPathComponent("auth.json")
        let saved = URL(fileURLWithPath: account.home).appendingPathComponent("auth.json")
        let history = root.appendingPathComponent("history.jsonl")
        try Data("chat".utf8).write(to: history)
        func login(_ value: String, at file: URL) throws {
            try Data(value.utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        }
        try login("A", at: current)
        try login("B", at: saved)
        let action = try CodexSwitch(current: root, saved: account, root: root)
        try action.exchange()
        XCTAssertEqual(try String(contentsOf: current), "B")
        XCTAssertEqual(try String(contentsOf: saved), "A")
        try login("B2", at: current)
        try action.exchange()
        XCTAssertEqual(try String(contentsOf: current), "A")
        XCTAssertEqual(try String(contentsOf: saved), "B2")
        XCTAssertEqual(try String(contentsOf: history), "chat")
        try FileManager.default.removeItem(at: saved)
        XCTAssertThrowsError(try action.exchange())
        try FileManager.default.createSymbolicLink(at: saved, withDestinationURL: history)
        XCTAssertThrowsError(try action.exchange())
        XCTAssertEqual(try String(contentsOf: current), "A")
    }
}

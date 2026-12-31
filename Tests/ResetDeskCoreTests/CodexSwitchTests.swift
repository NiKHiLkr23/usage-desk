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

    func testRejectsUnsafePermissionsEmptyFileHardlinkAndInvalidProfiles() throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = AccountStorage(root: root)
        let account = try storage.makeAccount(label: "Work", chromeProfile: nil, expectedEmail: nil)
        let currentDir = root.appendingPathComponent("codex-home", isDirectory: true)
        try FileManager.default.createDirectory(at: currentDir, withIntermediateDirectories: true)
        let current = currentDir.appendingPathComponent("auth.json")
        let saved = URL(fileURLWithPath: account.home).appendingPathComponent("auth.json")
        func writeLogin(_ value: String, at file: URL, mode: Int = 0o600) throws {
            try Data(value.utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
        }
        try writeLogin("A", at: current)
        try writeLogin("B", at: saved)

        // Reject world-readable credentials.
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: saved.path)
        let action = try CodexSwitch(current: currentDir, saved: account, root: root)
        XCTAssertThrowsError(try action.exchange())
        XCTAssertEqual(try String(contentsOf: current), "A")

        // Reject empty auth file.
        try writeLogin("", at: saved, mode: 0o600)
        XCTAssertThrowsError(try action.exchange())
        XCTAssertEqual(try String(contentsOf: current), "A")

        // Reject hardlinked auth file.
        try writeLogin("B", at: saved, mode: 0o600)
        let hardlink = root.appendingPathComponent("auth-link.json")
        try FileManager.default.linkItem(at: saved, to: hardlink)
        XCTAssertThrowsError(try action.exchange())
        try FileManager.default.removeItem(at: hardlink)

        // Reject invalid profile configurations and symlinked home directories.
        let unmanaged = LocalAccount(id: account.id, label: "Work", home: account.home, managed: false, provider: .codex)
        XCTAssertThrowsError(try CodexSwitch(current: currentDir, saved: unmanaged, root: root))
        let claude = LocalAccount(id: account.id, label: "Claude", home: account.home, managed: true, provider: .claude)
        XCTAssertThrowsError(try CodexSwitch(current: currentDir, saved: claude, root: root))
        let badID = LocalAccount(id: "not-a-uuid", label: "Work", home: account.home, managed: true, provider: .codex)
        XCTAssertThrowsError(try CodexSwitch(current: currentDir, saved: badID, root: root))
        let symlinkHome = root.appendingPathComponent("linked-home")
        try FileManager.default.createSymbolicLink(at: symlinkHome, withDestinationURL: currentDir)
        XCTAssertThrowsError(try CodexSwitch(current: symlinkHome, saved: account, root: root))
    }
}

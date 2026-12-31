import XCTest
import ResetDeskCore
@testable import ResetDesk

final class AccountActionsTests: XCTestCase {
    @MainActor func testRenameChangesOnlyLabelAndRejectsInvalidInput() throws {
        let store = AccountStore(demo: true)
        defer { store.shutdown() }
        store.selectedID = "work"
        let original = try XCTUnwrap(store.accounts.first { $0.id == "lab" })
        let usage = store.states["lab"]?.usage?.meters.first?.remaining
        try store.renameAccount("lab", label: "  Claude personal  ")
        var expected = original
        expected.label = "Claude personal"
        XCTAssertEqual(store.accounts.first { $0.id == "lab" }, expected)
        XCTAssertEqual(store.selectedID, "work")
        XCTAssertEqual(store.states["lab"]?.usage?.meters.first?.remaining, usage)
        for bad in ["  ", String(repeating: "a", count: 81), "Work\nPersonal", "Work\tPersonal"] {
            XCTAssertThrowsError(try store.renameAccount("lab", label: bad))
            XCTAssertEqual(store.accounts.first { $0.id == "lab" }, expected)
        }
        XCTAssertThrowsError(try store.renameAccount("removed", label: "Work"))
        try store.renameAccount("current", label: "Personal Codex")
        XCTAssertEqual(store.accounts.first { $0.id == "current" }?.label, "Personal Codex")
    }

    @MainActor func testOnlyUsableMatchedConnectionsSelectAnAccount() throws {
        let store = AccountStore(demo: true)
        defer { store.shutdown() }
        let good = try XCTUnwrap(store.states["work"])
        let prior = store.selectedID
        var failure = good
        failure.error = "Offline"
        store.states["work"] = failure
        store.completeConnection("work")
        XCTAssertNil(store.connectionCompleted)
        XCTAssertEqual(store.selectedID, prior)
        failure = good; failure.usage = nil
        store.states["work"] = failure
        store.completeConnection("work")
        XCTAssertNil(store.connectionCompleted)
        failure = good
        failure.info = AccountRead.Info(type: "chatgpt", email: "different@example.com", planType: "plus")
        store.states["work"] = failure
        store.completeConnection("work")
        XCTAssertNil(store.connectionCompleted)
        XCTAssertEqual(store.selectedID, prior)
        store.states["work"] = good
        store.completeConnection("work")
        XCTAssertEqual(store.connectionCompleted?.accountID, "work")
        XCTAssertEqual(store.selectedID, "work")
        let event = store.connectionCompleted
        store.completeConnection("work")
        XCTAssertNotEqual(store.connectionCompleted, event, "Reconnecting the same account emits a fresh event")
    }

    @MainActor func testQuickSummaryShowsQuotaAndResetWithoutTreatingStaleAsLive() throws {
        let store = AccountStore(demo: true)
        defer { store.shutdown() }
        let now = Date()
        var state = try XCTUnwrap(store.states["work"])
        let ready = AccountQuickSummary(state: state, now: now)
        XCTAssertEqual(ready.title, "42% left")
        XCTAssertTrue(ready.detail?.hasPrefix("Resets in") == true)
        XCTAssertEqual(AccountQuickSummary(state: state, signingIn: true).title, "Signing in…")
        state.error = "Offline"
        let stale = AccountQuickSummary(state: state)
        XCTAssertEqual(stale.title, "Needs attention")
        XCTAssertEqual(stale.detail, "Last known usage")
        state.signedOut = true
        XCTAssertTrue(AccountQuickSummary(state: state).needsConnection)
        XCTAssertEqual(AccountQuickSummary(state: state).title, "Sign-in needed")
        state.error = nil; state.signedOut = false
        XCTAssertEqual(AccountQuickSummary(state: state, now: now.addingTimeInterval(9000)).detail, "Awaiting update")
        state.usage = nil
        XCTAssertEqual(AccountQuickSummary(state: state).title, "Not reported")
        state.isLoading = true
        XCTAssertEqual(AccountQuickSummary(state: state).title, "Updating…")
    }

    @MainActor func testSwitchEligibilityChecksSignInMismatchAndDuplicateIdentity() throws {
        let demo = AccountStore(demo: true)
        defer { demo.shutdown() }
        let demoWork = try XCTUnwrap(demo.accounts.first { $0.id == "work" })
        if case .unavailable = demo.switchEligibility(for: demoWork) {} else {
            XCTFail("Demo mode must not allow switching")
        }

        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = "in.nikhilkr.resetdesk.switch-eligibility." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let target = try AccountStorage(root: root).makeAccount(label: "Work", chromeProfile: nil, expectedEmail: "work@example.com")
        let current = LocalAccount(id: "current", label: "Current Codex account", home: root.appendingPathComponent(".codex").path, managed: false)
        let store = AccountStore(storageRoot: root, preferences: defaults, accounts: [current, target], states: [:])
        defer { store.shutdown() }

        if case .unavailable = store.switchEligibility(for: target) {} else {
            XCTFail("Signed-out current account must block switching")
        }

        store.states["current"] = AccountState(info: .init(type: "chatgpt", email: "Primary@example.com", planType: "plus"), workspaceID: "ws-1")
        store.states[target.id] = AccountState(info: .init(type: "chatgpt", email: "wrong@example.com", planType: "plus"), workspaceID: "ws-2")
        if case .unavailable(let reason) = store.switchEligibility(for: target) {
            XCTAssertTrue(reason.contains("expected email"))
        } else {
            XCTFail("Expected email mismatch must block switching")
        }

        store.accounts[1].expectedEmail = nil
        store.states[target.id] = AccountState(info: .init(type: "chatgpt", email: "primary@example.com", planType: "plus"), workspaceID: "ws-1")
        XCTAssertEqual(store.switchEligibility(for: store.accounts[1]), .alreadyActive)

        store.states[target.id] = AccountState(info: .init(type: "chatgpt", email: "work@example.com", planType: "plus"), workspaceID: "ws-2")
        XCTAssertEqual(store.switchEligibility(for: store.accounts[1]), .available)
    }

    @MainActor func testSwitchAccountExchangesFilesVerifiesAndRollsBackOnFailure() async throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let codexHome = root.appendingPathComponent(".codex", isDirectory: true)
        try FileManager.default.createDirectory(at: codexHome, withIntermediateDirectories: true)
        let storage = AccountStorage(root: root)
        let saved = try storage.makeAccount(label: "Work", chromeProfile: "Profile 2", expectedEmail: "work@example.com")
        let current = LocalAccount(id: "current", label: "Current Codex account", home: codexHome.path, managed: false, chromeProfile: "Default")

        let currentAuth = codexHome.appendingPathComponent("auth.json")
        let savedAuth = URL(fileURLWithPath: saved.home).appendingPathComponent("auth.json")
        func writeAuth(_ value: String, to file: URL) throws {
            try Data(value.utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        }
        try writeAuth("token-a", to: currentAuth)
        try writeAuth("token-b", to: savedAuth)

        let suite = "in.nikhilkr.resetdesk.switch-test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let initialStates: [String: AccountState] = [
            "current": AccountState(info: .init(type: "chatgpt", email: "personal@example.com", planType: "plus"), workspaceID: "ws-a"),
            saved.id: AccountState(info: .init(type: "chatgpt", email: "work@example.com", planType: "pro"), workspaceID: "ws-b"),
        ]

        // 1. Running desktop app blocks switch before touching files.
        let blockedEnv = CodexSwitchEnvironment(
            defaultCodexHome: { codexHome },
            desktopAppURL: { nil },
            isDesktopRunning: { true },
            isExecutableFile: { _ in true },
            verifyLogin: { _, _, _ in }
        )
        let blockedStore = AccountStore(storageRoot: root, preferences: defaults, accounts: [current, saved], states: initialStates, switchEnvironment: blockedEnv)
        let blocked = await blockedStore.switchAccount(to: saved)
        XCTAssertFalse(blocked)
        XCTAssertEqual(blockedStore.switchNotice?.kind, .error)
        XCTAssertEqual(try String(contentsOf: currentAuth), "token-a")
        XCTAssertEqual(try String(contentsOf: savedAuth), "token-b")

        // 2. Post-swap verification failure rolls back both files and preserves metadata.
        let rollbackEnv = CodexSwitchEnvironment(
            defaultCodexHome: { codexHome },
            desktopAppURL: { nil },
            isDesktopRunning: { false },
            isExecutableFile: { _ in true },
            verifyLogin: { account, _, expected in
                // Fail once files have been swapped (when current expects work@example.com).
                if account.id == "current", expected.info?.email == "work@example.com" {
                    throw DeskError.message("Simulated post-swap mismatch.")
                }
            }
        )
        let rollbackStore = AccountStore(storageRoot: root, preferences: defaults, accounts: [current, saved], states: initialStates, switchEnvironment: rollbackEnv)
        let rolledBack = await rollbackStore.switchAccount(to: saved)
        XCTAssertFalse(rolledBack)
        XCTAssertEqual(rollbackStore.switchNotice?.kind, .error)
        XCTAssertTrue(rollbackStore.switchNotice?.message.contains("Restored the previous login.") == true)
        XCTAssertEqual(try String(contentsOf: currentAuth), "token-a")
        XCTAssertEqual(try String(contentsOf: savedAuth), "token-b")
        XCTAssertEqual(rollbackStore.accounts[0].label, "Current Codex account")

        // 3. CLI-only switch succeeds without desktop app and updates metadata + UserDefaults.
        let cliOnlyEnv = CodexSwitchEnvironment(
            defaultCodexHome: { codexHome },
            desktopAppURL: { nil },
            isDesktopRunning: { false },
            isExecutableFile: { _ in true },
            verifyLogin: { account, _, expected in
                let token = try String(contentsOf: URL(fileURLWithPath: account.home).appendingPathComponent("auth.json"))
                let expectedToken = expected.info?.email == "work@example.com" ? "token-b" : "token-a"
                if token != expectedToken {
                    throw DeskError.message("Token mismatch")
                }
            }
        )
        let store = AccountStore(storageRoot: root, preferences: defaults, accounts: [current, saved], states: initialStates, switchEnvironment: cliOnlyEnv)
        let succeeded = await store.switchAccount(to: saved)
        XCTAssertTrue(succeeded)
        XCTAssertEqual(try String(contentsOf: currentAuth), "token-b")
        XCTAssertEqual(try String(contentsOf: savedAuth), "token-a")
        XCTAssertEqual(store.accounts[0].label, "Work")
        XCTAssertEqual(store.accounts[0].chromeProfile, "Profile 2")
        XCTAssertNil(store.accounts[0].expectedEmail)
        XCTAssertEqual(store.accounts[1].label, "personal@example.com")
        XCTAssertEqual(store.accounts[1].chromeProfile, "Default")
        XCTAssertEqual(store.accounts[1].expectedEmail, "personal@example.com")
        XCTAssertEqual(defaults.string(forKey: "currentAccountLabel"), "Work")
        XCTAssertEqual(defaults.string(forKey: "currentChromeProfile"), "Profile 2")
        XCTAssertEqual(store.selectedID, "current")
        XCTAssertEqual(store.switchNotice?.kind, .success)
        XCTAssertTrue(store.switchNotice?.message.contains("Codex CLI verified") == true)
    }
}

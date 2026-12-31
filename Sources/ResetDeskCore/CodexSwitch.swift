import Foundation
import Darwin

/// Exchange the two logins as a single filesystem operation. Codex retains
/// ownership of the contents, including any rotations of its refresh tokens.
public struct CodexSwitch {
    private let current: URL
    private let saved: URL

    public init(current: URL, saved: LocalAccount, root: URL) throws {
        let expected = root.appendingPathComponent("accounts").appendingPathComponent(saved.id)
        guard saved.provider == .codex, saved.managed, UUID(uuidString: saved.id) != nil,
              expected.path == saved.home, expected.resolvingSymlinksInPath().path == expected.path,
              current.resolvingSymlinksInPath().path == current.path else {
            throw DeskError.message("Switching requires a local Usage Desk profile and a direct Codex home.")
        }
        self.current = current.appendingPathComponent("auth.json")
        self.saved = expected.appendingPathComponent("auth.json")
    }

    public func exchange() throws {
        for file in [current, saved] {
            var info = stat()
            guard lstat(file.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
                  info.st_uid == geteuid(), info.st_nlink == 1, info.st_size > 0,
                  info.st_mode & 0o077 == 0 else {
                throw DeskError.message("Both accounts need private, file-based Codex logins. Check the sign-ins and file permissions.")
            }
        }
        guard renamex_np(current.path, saved.path, UInt32(RENAME_SWAP)) == 0 else {
            throw DeskError.message("macOS could not exchange these logins. Both must be on the same writable volume.")
        }
    }
}

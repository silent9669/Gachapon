// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Darwin
import Foundation
import Synchronization
import LauncherCore

/// Hold one shared install-root lock path for the operation's lifetime. Explicitly
/// unlock before closing: a concurrent spawn can temporarily retain the open-file
/// description even with CLOEXEC. Retain the lock file so its inode stays stable.
public final class InstallLock: Sendable {
    public enum Mode: Sendable { case exclusive, shared }
    private let handle: Mutex<FileHandle?>

    /// `patience` waits for a holder that is only reading. It blocks the thread, so use it on BlockingIO.
    public init(fs: ContainedFileSystem, path: SafeRelativePath, mode: Mode = .exclusive, patience: Duration = .zero) throws {
        let opened = try fs.openForWriting(at: path, truncate: false)
        let deadline = ContinuousClock.now + patience
        do {
            while true {
                guard !Task.isCancelled else { throw LauncherError.cancelled }
                if flock(opened.fileDescriptor, (mode == .exclusive ? LOCK_EX : LOCK_SH) | LOCK_NB) == 0 { break }
                if errno == EWOULDBLOCK || errno == EAGAIN {
                    guard ContinuousClock.now < deadline else { throw LauncherError.busy("install root in use") }
                    usleep(10_000)
                    continue
                }
                guard errno == EINTR else { throw LauncherError.io("Cannot lock install root") }
            }
        } catch { try? opened.close(); throw error }
        handle = Mutex(opened)
    }

    /// Ownership barriers must unlock before publishing completion, even if
    /// references to this wrapper outlive the barrier. Repeated release is inert.
    package func release() {
        handle.withLock { value in
            guard let opened = value else { return }
            // flock belongs to the shared open-file description, not just this descriptor.
            // Closing alone can leave it held until a concurrent posix_spawn reaches exec.
            while flock(opened.fileDescriptor, LOCK_UN) != 0 {
                if errno != EINTR { break }
            }
            try? opened.close()
            value = nil
        }
    }

    deinit { release() }
}

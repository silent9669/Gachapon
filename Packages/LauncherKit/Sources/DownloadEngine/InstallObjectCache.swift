// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import LauncherCore

/// Called under install ownership, after the immutable plan has been persisted.
/// True means size/digest verified and moved without a second payload allocation.
public protocol InstallObjectCache: Sendable {
    func adopt(_ object: ChunkObject, to destination: SafeRelativePath, fs: ContainedFileSystem) async throws -> Bool
}

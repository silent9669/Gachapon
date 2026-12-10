// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

public enum LauncherError: Error, Sendable, Equatable {
    case malformedPatch
    case unsupportedCompressor
    case unsafePath(String)
    case invalidDigest(String)
    case sizeMismatch(path: String, expected: Int64, actual: Int64)
    case digestMismatch(path: String, expected: String, actual: String)
    case insufficientSpace(required: Int64, available: Int64)
    case http(status: Int, url: URL)
    case transport(String)
    case io(String)
    case busy(String)
    case fileTooLarge(path: String, limit: Int)
    case consentRequired(String)
    case processSpawnFailed(errno: Int32)
    case processFailed(executable: String, exitCode: Int32, stderrTail: String)
    case gameEditionMismatch
    case gameEditionUnknown
    case gameDistributionUnsupported
    case languageRestartFailed
    case genshinFpsRiskNotAcknowledged
    case rosettaMissing
    case rosettaInstallerUnavailable
    case cancelled
    case journalCorrupt(String)
}

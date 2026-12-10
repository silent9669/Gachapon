// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
public enum FailureStage: String, Codable, Sendable {
    case download, verify, stage, commit, cleanup, runtimeInstall, gptkImport, prefixCreation, launch
}


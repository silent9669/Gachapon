// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch

enum LaunchUIState: Sendable, Equatable {
    case starting(LaunchStage)
    case running
    case ready
    case failed(LaunchFailureInfo)
    case recoveryNeeded(String)
}

struct LaunchFailureInfo: Sendable, Equatable {
    let stage: LaunchStage
    let message: String
    let hasLog: Bool
    let unverifiedBuild: Bool
}

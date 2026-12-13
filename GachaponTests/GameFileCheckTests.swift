// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import Gachapon

@Test func gameFileCheckReportsMissingFilesFromPkgVersion() {
    let list = """
    {"remoteName":"GameAssembly.dll","md5":"x","fileSize":576775472}
    {"remoteName":"UnityPlayer.dll","md5":"y","fileSize":39286576}
    {"remoteName":"../escape.dll","md5":"z","fileSize":1}
    not json
    """
    let missing = GameFileCheck.missing(pkgVersion: list) { $0 == "UnityPlayer.dll" }
    #expect(missing == .init(count: 1, bytes: 576775472, sample: "GameAssembly.dll"))
    #expect(GameFileCheck.missing(pkgVersion: list) { _ in true } == nil)
}

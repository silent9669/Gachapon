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

@Test func gameFileCheckIgnoresInGameDeletedResources() {
    let list = """
    {"remoteName":"ZenlessZoneZero.exe","md5":"a","fileSize":655360}
    {"remoteName":"GameAssembly.dll","md5":"b","fileSize":576775472}
    {"remoteName":"ZenlessZoneZero_Data/il2cpp_data/Metadata/global-metadata.dat","md5":"c","fileSize":41943040}
    {"remoteName":"ZenlessZoneZero_Data/StreamingAssets/Blocks/chapter1.blk","md5":"d","fileSize":2147483648}
    {"remoteName":"ZenlessZoneZero_Data/StreamingAssets/Video/cutscene_01.usm","md5":"e","fileSize":524288000}
    {"remoteName":"ZenlessZoneZero_Data\\\\StreamingAssets\\\\Audio\\\\Windows\\\\Full\\\\voice.pck","md5":"f","fileSize":104857600}
    {"remoteName":"ZenlessZoneZero_Data/Persistent/Blocks/extra.blk","md5":"g","fileSize":10485760}
    """
    let present: Set<String> = [
        "ZenlessZoneZero.exe",
        "GameAssembly.dll",
        "ZenlessZoneZero_Data/il2cpp_data/Metadata/global-metadata.dat",
    ]
    #expect(GameFileCheck.missing(pkgVersion: list) { present.contains($0) } == nil)

    // Missing core runtime files are still caught, without counting deleted StreamingAssets files.
    let withoutMetadata = present.subtracting(["ZenlessZoneZero_Data/il2cpp_data/Metadata/global-metadata.dat"])
    #expect(GameFileCheck.missing(pkgVersion: list) { withoutMetadata.contains($0) }
        == .init(count: 1, bytes: 41943040, sample: "ZenlessZoneZero_Data/il2cpp_data/Metadata/global-metadata.dat"))
}

@Test func gameFileCheckOnDiskAllowsDeletedZZZStreamingAssets() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("gachapon-filecheck-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let metadataDir = root.appendingPathComponent("ZenlessZoneZero_Data/il2cpp_data/Metadata", isDirectory: true)
    try FileManager.default.createDirectory(at: metadataDir, withIntermediateDirectories: true)
    try Data().write(to: root.appendingPathComponent("ZenlessZoneZero.exe"))
    try Data().write(to: root.appendingPathComponent("GameAssembly.dll"))
    try Data().write(to: metadataDir.appendingPathComponent("global-metadata.dat"))

    let pkgVersion = """
    {"remoteName":"ZenlessZoneZero.exe","md5":"a","fileSize":10}
    {"remoteName":"GameAssembly.dll","md5":"b","fileSize":20}
    {"remoteName":"ZenlessZoneZero_Data/il2cpp_data/Metadata/global-metadata.dat","md5":"c","fileSize":30}
    {"remoteName":"ZenlessZoneZero_Data/StreamingAssets/Blocks/past_story.blk","md5":"d","fileSize":999999}
    {"remoteName":"ZenlessZoneZero_Data/StreamingAssets/Video/past_story.usm","md5":"e","fileSize":888888}
    """
    try Data(pkgVersion.utf8).write(to: root.appendingPathComponent("pkg_version"))

    #expect(GameFileCheck.missing(in: root) == nil)

    try FileManager.default.removeItem(at: root.appendingPathComponent("GameAssembly.dll"))
    #expect(GameFileCheck.missing(in: root) == .init(count: 1, bytes: 20, sample: "GameAssembly.dll"))
}

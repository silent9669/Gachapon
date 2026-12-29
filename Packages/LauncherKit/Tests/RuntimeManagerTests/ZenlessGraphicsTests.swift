// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import TestSupport
import Testing
@testable import RuntimeManager

@Suite struct ZenlessGraphicsTests {
    /// The layout the game writes; "10" also appears in a later map that must not change.
    private let text = Data("""
    {\r
        "$Type" : "MoleMole.GeneralLocalData",
        "curAccountName" : "Belle é",
        "SystemSettingDataMap" : {
            "110" : { "$Type" : "MoleMole.SystemSettingLocalData", "Version" : 0, "Data" : 2 },
            "3" : { "$Type" : "MoleMole.SystemSettingLocalData", "Version" : 1, "Data" : 0 },
            "13162" : {
                "$Type" : "MoleMole.SystemSettingLocalData",
                "Version" : 0,
                "Data"    : 2
            },
            "10" : { "$Type" : "MoleMole.SystemSettingLocalData", "Version" : 0, "Data" : 2 }
        },
        "KeyboardBindingMap" : { "10" : { "Data" : 7 }, "13" : { "Data" : 7 } }
    }
    """.utf8)

    @Test func maskedTextRoundTripsAndForeignBytesAreRefused() throws {
        let file = ZenlessGraphics.encode(text)
        #expect(ZenlessGraphics.decode(file) == text)
        #expect(ZenlessGraphics.decode(text) == nil && ZenlessGraphics.decode(file.dropLast()) == nil && ZenlessGraphics.decode(Data()) == nil)
        #expect(ZenlessGraphics.entries(text) == [.preset: 0, .characterAnimation: 2, .shadows: 2])
    }

    @Test func aLevelChangesOnlySavedEntriesAndRestoreIsByteExact() throws {
        let temp = try TempDir(), game = temp.url.appendingPathComponent("Data"), support = temp.url.appendingPathComponent("Support")
        let file = game.appendingPathComponent(ZenlessGraphics.path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: support.appendingPathComponent("Games/zzz"), withIntermediateDirectories: true)
        let original = ZenlessGraphics.encode(text)
        try original.write(to: file)
        let backup = try SafeRelativePath("Games/zzz/in-game-graphics.json")
        func apply(_ level: GameGraphicsLevel?) throws {
            try ZenlessGraphics.apply(level, game: ContainedFileSystem(root: game), support: ContainedFileSystem(root: support), backup: backup)
        }
        try apply(nil)
        #expect(try Data(contentsOf: file) == original)
        try apply(.medium); try apply(.low)
        #expect(ZenlessGraphics.read(dataFolder: game) == [.preset: 3, .characterAnimation: 0, .shadows: 0])
        let changed = try #require(ZenlessGraphics.decode(Data(contentsOf: file)).flatMap { String(data: $0, encoding: .utf8) })
        #expect(changed.contains(#""KeyboardBindingMap" : { "10" : { "Data" : 7 }, "13" : { "Data" : 7 } }"#))
        #expect(changed.contains(#""Version" : 0, "Data" : 2 },"#))
        try apply(nil)
        #expect(try Data(contentsOf: file) == original)
        #expect(!FileManager.default.fileExists(atPath: support.appendingPathComponent(backup.description).path))
        // One choice: the rest stays the player's own, and a level goes under it.
        let options: [ZenlessGraphics.Entry: Int] = [.shadows: 1]
        func choose(_ level: GameGraphicsLevel?) throws {
            try ZenlessGraphics.apply(level, options: options, game: ContainedFileSystem(root: game), support: ContainedFileSystem(root: support), backup: backup)
        }
        try choose(nil)
        #expect(ZenlessGraphics.read(dataFolder: game) == [.preset: 3, .characterAnimation: 2, .shadows: 1])
        try choose(.low)
        #expect(ZenlessGraphics.read(dataFolder: game) == [.preset: 3, .characterAnimation: 0, .shadows: 1])
        #expect(ZenlessGraphics.own(dataFolder: game, supportRoot: support, gameID: "zzz") == [.preset: 0, .characterAnimation: 2, .shadows: 2])
        try choose(nil)
        #expect(ZenlessGraphics.read(dataFolder: game) == [.preset: 3, .characterAnimation: 2, .shadows: 1])
        try apply(nil)
        #expect(try Data(contentsOf: file) == original)
        // Super resolution, over a backup from before Gachapon read it: its original is kept too, and the rest of the menu stays the player's.
        let sharp = ZenlessGraphics.encode(try #require(ZenlessGraphics.replacing([:], in: Data(String(decoding: text, as: UTF8.self)
            .replacingOccurrences(of: #""110" :"#, with: ##""22004" : { "Data" : 0 }, "22005" : { "Data" : 3 }, "110" :"##).utf8))))
        try sharp.write(to: file)
        func upscale(_ level: GameGraphicsLevel?) throws {
            try ZenlessGraphics.apply(level, options: ZenlessGraphics.balancedUpscaler, game: ContainedFileSystem(root: game), support: ContainedFileSystem(root: support), backup: backup)
        }
        try upscale(nil)
        #expect(ZenlessGraphics.read(dataFolder: game) == [.preset: 0, .characterAnimation: 2, .shadows: 2, .upscaler: 2, .upscalerQuality: 2])
        try apply(nil)
        #expect(try Data(contentsOf: file) == sharp && !FileManager.default.fileExists(atPath: support.appendingPathComponent(backup.description).path))
        try apply(.low); try upscale(.low)
        #expect(ZenlessGraphics.own(dataFolder: game, supportRoot: support, gameID: "zzz")?[.upscalerQuality] == 3)
        try apply(.low)
        #expect(ZenlessGraphics.read(dataFolder: game) == [.preset: 3, .characterAnimation: 0, .shadows: 0, .upscaler: 0, .upscalerQuality: 3])
        try apply(nil)
        #expect(try Data(contentsOf: file) == sharp)
        // No level changes frame generation; a choice does, and the engine decides between DLSS and FSR.
        let generated = ZenlessGraphics.encode(Data(String(decoding: text, as: UTF8.self)
            .replacingOccurrences(of: #""110" :"#, with: ##""22006" : { "Data" : 2 }, "110" :"##).utf8))
        try generated.write(to: file)
        try upscale(.low)
        #expect(ZenlessGraphics.read(dataFolder: game)?[.frameGeneration] == 2)
        func start(_ options: [ZenlessGraphics.Entry: Int] = [:], dlss: Bool) throws -> Int? {
            try ZenlessGraphics.apply(nil, options: options, dlss: dlss, game: ContainedFileSystem(root: game), support: ContainedFileSystem(root: support), backup: backup)
            return ZenlessGraphics.read(dataFolder: game)?[.frameGeneration]
        }
        #expect(try start(dlss: true) == 1)
        #expect(try start([.frameGeneration: 0], dlss: true) == 0)
        #expect(try start(dlss: true) == 1)
        #expect(try start(dlss: false) == 2)
        try apply(nil)
        #expect(try Data(contentsOf: file) == generated)
        // A file in another format is left alone.
        try Data("other".utf8).write(to: file)
        try apply(.low)
        #expect(try Data(contentsOf: file) == Data("other".utf8))
    }
}

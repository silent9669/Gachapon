// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import RuntimeManager

private func json(_ value: GameGraphics.Value?) -> [String: Any]? {
    guard case .binary(let data)? = value else { return nil }
    return GameGraphics.jsonObject(data)
}

private func apply(_ writes: [GameGraphics.Write], to values: [String: GameGraphics.Value]) -> [String: GameGraphics.Value] {
    var values = values
    for write in writes { values[write.name] = write.value }
    return values
}

@Suite struct GameGraphicsTests {
    @Test func parseQueryReadsNamesWithSpacesAndDwords() {
        let output = """
        HKEY_CURRENT_USER\\Software\\miHoYo\\ZenlessZoneZero
            Screenmanager Fullscreen mode_h3630240806    REG_DWORD    0x3
            GENERAL_DATA_h2389025596    REG_BINARY    7B7D00
            Text    REG_SZ    ignored
        """
        let values = GameGraphics.parseQuery(output)
        #expect(values["Screenmanager Fullscreen mode_h3630240806"] == .dword(3))
        #expect(values["GENERAL_DATA_h2389025596"] == .binary(Data([0x7B, 0x7D, 0x00])))
        #expect(values.count == 2)
    }

    @Test func genshinChangesExistingEntriesOfBothListsAndRestoresThem() throws {
        let graphics = #"{"currentVolatielGrade":-1,"customVolatileGrades":[{"key":1,"value":2},{"key":3,"value":4},{"key":21,"value":2}],"volatileVersion":"x"}"#
        let perf = #"{"saveItems":[{"entryType":1,"index":1,"itemVersion":"x"},{"entryType":3,"index":3,"itemVersion":"x"},{"entryType":18,"index":3,"itemVersion":"x"}],"portedVersion":"x"}"#
        var payload = try JSONSerialization.data(withJSONObject: ["deviceUUID": "keep", "graphicsData": graphics, "globalPerfData": perf])
        payload.append(0)
        let values: [String: GameGraphics.Value] = ["GENERAL_DATA_h2389025596": .binary(payload)]
        let request = GameGraphicsRequest(registryKey: "k", settings: .genshin, level: .low, fullscreen: nil)
        let planned = GameGraphics.plan(request, values: values, backup: [:])
        #expect(planned.writes.count == 1)
        let object = try #require(json(apply(planned.writes, to: values)["GENERAL_DATA_h2389025596"]))
        #expect(object["deviceUUID"] as? String == "keep")
        let newGraphics = try #require(GameGraphics.jsonObject(Data((object["graphicsData"] as? String ?? "").utf8)))
        let grades = try #require(newGraphics["customVolatileGrades"] as? [[String: Int]])
        // FPS (1) and dynamic character resolution (21) stay; shadows become Low; nothing is added.
        #expect(grades == [["key": 1, "value": 2], ["key": 3, "value": 2], ["key": 21, "value": 2]])
        #expect(newGraphics["currentVolatielGrade"] as? Int == 2)
        let items = try #require(GameGraphics.jsonObject(Data((object["globalPerfData"] as? String ?? "").utf8))?["saveItems"] as? [[String: Any]])
        #expect(items.map { $0["index"] as? Int } == [1, 1, 1])
        #expect(planned.backup["GENERAL_DATA_h2389025596"]?["graphicsData"] as? String == graphics)

        // The game's own settings again: the saved lists come back and the backup empties.
        let changed = apply(planned.writes, to: values)
        let restored = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .genshin, level: nil, fullscreen: nil),
            values: changed, backup: planned.backup)
        #expect(restored.backup.isEmpty)
        let back = try #require(json(apply(restored.writes, to: changed)["GENERAL_DATA_h2389025596"]))
        #expect(back["graphicsData"] as? String == graphics && back["globalPerfData"] as? String == perf)
    }

    @Test func starRailUsesCustomQualityAndOnlyKeysTheModelHas() throws {
        let model = Data(#"{"FPS":60,"RenderScale":1.4,"ShadowQuality":5,"AAMode":1}"#.utf8) + Data([0])
        let values: [String: GameGraphics.Value] = ["GraphicsSettings_Model_h2986158309": .binary(model),
            "GraphicsSettings_GraphicsQuality_h523255858": .dword(5), "Screenmanager Fullscreen mode_h3630240806": .dword(3)]
        let planned = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .starRail, level: .lowest, fullscreen: true),
            values: values, backup: [:])
        let after = apply(planned.writes, to: values)
        let object = try #require(json(after["GraphicsSettings_Model_h2986158309"]))
        #expect(object["RenderScale"] as? Double == 0.8 && object["ShadowQuality"] as? Int == 2 && object["FPS"] as? Int == 60)
        #expect(object["LightQuality"] == nil && object["AAMode"] as? Int == 1)
        #expect(after["GraphicsSettings_GraphicsQuality_h523255858"] == .dword(0))
        #expect(after["Screenmanager Fullscreen mode_h3630240806"] == .dword(1))
        // The older flag doesn't exist here, so it isn't created.
        #expect(after["Screenmanager Is Fullscreen mode_h3981298716"] == nil)
        #expect(planned.backup["GraphicsSettings_GraphicsQuality_h523255858"]?[""] as? Int == 5)
        // A second launch keeps the first originals.
        let again = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .starRail, level: .lowest, fullscreen: true),
            values: after, backup: planned.backup)
        #expect(again.writes.isEmpty && again.backup["Screenmanager Fullscreen mode_h3630240806"]?[""] as? Int == 3)
        let restored = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .starRail, level: nil, fullscreen: nil),
            values: after, backup: planned.backup)
        let back = apply(restored.writes, to: after)
        #expect(json(back["GraphicsSettings_Model_h2986158309"])?["RenderScale"] as? Double == 1.4)
        #expect(back["GraphicsSettings_GraphicsQuality_h523255858"] == .dword(5) && back["Screenmanager Fullscreen mode_h3630240806"] == .dword(3))
        #expect(restored.backup.isEmpty)
    }

    /// One entry changes alone, over a level or the player's own menu, and comes back.
    @Test func singleChoicesChangeOnlyTheirEntry() throws {
        let model = Data(#"{"FPS":60,"RenderScale":1.4,"ShadowQuality":4,"SFXQuality":4}"#.utf8) + Data([0]), name = "GraphicsSettings_Model_h2986158309"
        let rail: [String: GameGraphics.Value] = [name: .binary(model), "GraphicsSettings_GraphicsQuality_h523255858": .dword(5)]
        func railPlan(_ level: GameGraphicsLevel?, _ options: [String: Int], _ values: [String: GameGraphics.Value], _ backup: GameGraphics.Backup) -> (values: [String: GameGraphics.Value], backup: GameGraphics.Backup) {
            let planned = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .starRail, level: level, fullscreen: nil, options: options), values: values, backup: backup)
            return (apply(planned.writes, to: values), planned.backup)
        }
        let low = railPlan(.low, ["RenderScale": 60], rail, [:]), lowModel = try #require(json(low.values[name]))
        #expect(lowModel["RenderScale"] as? Double == 0.6 && lowModel["ShadowQuality"] as? Int == 2 && lowModel["FPS"] as? Int == 60)
        // Without the level its other entries are the player's again.
        let single = railPlan(nil, ["ShadowQuality": 0], low.values, low.backup), singleModel = try #require(json(single.values[name]))
        #expect(singleModel["RenderScale"] as? Double == 1.4 && singleModel["ShadowQuality"] as? Int == 0 && singleModel["SFXQuality"] as? Int == 4)
        #expect(single.values["GraphicsSettings_GraphicsQuality_h523255858"] == .dword(0))
        let back = railPlan(nil, [:], single.values, single.backup)
        #expect(json(back.values[name])?["ShadowQuality"] as? Int == 4 && back.backup.isEmpty)

        let graphics = #"{"currentVolatielGrade":4,"customVolatileGrades":[{"key":1,"value":2},{"key":3,"value":4},{"key":5,"value":4}]}"#
        let perf = #"{"saveItems":[{"entryType":1,"index":1},{"entryType":3,"index":3},{"entryType":5,"index":3},{"entryType":18,"index":3}]}"#
        let data = "GENERAL_DATA_h2389025596"
        var values: [String: GameGraphics.Value] = [data: .binary(try JSONSerialization.data(withJSONObject: ["graphicsData": graphics, "globalPerfData": perf]))]
        var backup: GameGraphics.Backup = [:]
        func genshin(_ level: GameGraphicsLevel?, _ options: [String: Int]) throws -> (items: [Int], grade: Int?) {
            let planned = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .genshin, level: level, fullscreen: nil, options: options), values: values, backup: backup)
            values = apply(planned.writes, to: values); backup = planned.backup
            let object = try #require(json(values[data]))
            let list = try #require(GameGraphics.jsonObject(Data((object["globalPerfData"] as? String ?? "").utf8))?["saveItems"] as? [[String: Any]])
            return (list.compactMap { $0["index"] as? Int }, GameGraphics.jsonObject(Data((object["graphicsData"] as? String ?? "").utf8))?["currentVolatielGrade"] as? Int)
        }
        #expect(try genshin(.low, ["5": 2]) == ([1, 1, 2, 1], -1))
        #expect(try genshin(nil, ["5": 0]) == ([1, 3, 0, 3], -1))
        #expect(try genshin(nil, [:]) == ([1, 3, 3, 3], 4))
        #expect(backup.isEmpty)
    }

    @Test func resolutionReplacesTheNativeOneAndComesBack() {
        let values: [String: GameGraphics.Value] = ["Screenmanager Resolution Width_h182942802": .dword(1728),
            "Screenmanager Resolution Height_h2627697771": .dword(1117), "Screenmanager Resolution Use Native_h1405027254": .dword(1)]
        let planned = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .screenOnly, level: nil, fullscreen: nil,
            resolution: GameResolution(width: 1382, height: 892)), values: values, backup: [:])
        let after = apply(planned.writes, to: values)
        #expect(after["Screenmanager Resolution Width_h182942802"] == .dword(1382) && after["Screenmanager Resolution Height_h2627697771"] == .dword(892))
        #expect(after["Screenmanager Resolution Use Native_h1405027254"] == .dword(0))
        let restored = GameGraphics.plan(GameGraphicsRequest(registryKey: "k", settings: .screenOnly, level: nil, fullscreen: nil),
            values: after, backup: planned.backup)
        #expect(apply(restored.writes, to: after) == values && restored.backup.isEmpty)
    }

    @Test func levelsStepWithinRange() {
        #expect(GameGraphicsLevel.lowest.lower == nil && GameGraphicsLevel.high.higher == nil)
        #expect(GameGraphicsLevel.medium.lower == .low && GameGraphicsLevel.medium.higher == .high && GameGraphicsLevel.low < .high)
    }
}

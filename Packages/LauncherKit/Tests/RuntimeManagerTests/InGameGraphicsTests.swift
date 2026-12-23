// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import RuntimeManager

@Suite struct InGameGraphicsTests {
    private func hex(_ text: String) -> String {
        // Wine wraps long values: a comma and a backslash, then two spaces.
        let bytes = (Data(text.utf8) + Data([0])).map { String(format: "%02x", $0) }
        return stride(from: 0, to: bytes.count, by: 20).map { bytes[$0..<min($0 + 20, bytes.count)].joined(separator: ",") }.joined(separator: ",\\\n  ")
    }

    @Test func readsStarRailFromWinesRegistryFileWithTheOriginals() throws {
        let model = #"{"FPS":60,"RenderScale":0.8,"ShadowQuality":2,"SFXQuality":1,"AAMode":1}"#
        let text = """
        WINE REGISTRY Version 2
        [Software\\\\miHoYo\\\\\\x5d29\\x574f\\xff1a\\x661f\\x7a79\\x94c1\\x9053] 1798006033
        #time=1dd92a3da61e7b2
        "GraphicsSettings_GraphicsQuality_h523255858"=dword:0000000a
        "GraphicsSettings_Model_h2986158309"=hex:\(hex(model))
        "Name with \\"quotes\\""="text"

        [Software\\\\Other] 1
        "GraphicsSettings_GraphicsQuality_h523255858"=dword:00000001
        """
        let values = InGameGraphics.registry(text, key: "HKCU\\Software\\miHoYo\\崩坏：星穹铁道")
        #expect(values["GraphicsSettings_GraphicsQuality_h523255858"] == .dword(10) && values.count == 2)
        let graphics = try #require(InGameGraphics.read(values: values, settings: .starRail,
            backup: ["GraphicsSettings_Model_h2986158309": ["RenderScale": 1.4, "ShadowQuality": 5]]))
        #expect(graphics.now == ["RenderScale": 80, "ShadowQuality": 2, "SFXQuality": 1])
        #expect(graphics.own == ["RenderScale": 140, "ShadowQuality": 5, "SFXQuality": 1])
        #expect(graphics.next(level: .high, options: nil, settings: .starRail) == ["RenderScale": 100, "ShadowQuality": 4, "SFXQuality": 4])
        #expect(graphics.next(level: nil, options: ["SFXQuality": 3, "Unknown": 1], settings: .starRail) == ["RenderScale": 140, "ShadowQuality": 5, "SFXQuality": 3])
        #expect(InGameGraphics.registry(text, key: "HKCU\\Software\\Missing").isEmpty)
    }

    @Test func readsGenshinsPerformanceEntries() throws {
        let perf = #"{"saveItems":[{"entryType":3,"index":3},{"entryType":2,"index":2},{"entryType":1,"index":1}]}"#
        let data = try JSONSerialization.data(withJSONObject: ["globalPerfData": perf, "graphicsData": "{}"])
        let graphics = try #require(InGameGraphics.read(values: ["GENERAL_DATA_h2389025596": .binary(data)], settings: .genshin, backup: [:]))
        // Entry 1 is the frame rate, which the FPS settings own.
        #expect(graphics.now == ["3": 3, "2": 2] && graphics.own == graphics.now)
        #expect(graphics.next(level: .low, options: nil, settings: .genshin) == ["3": 1, "2": 8])
        #expect(InGameGraphics.read(values: [:], settings: .genshin, backup: [:]) == nil)
    }
}

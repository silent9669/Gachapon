// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import Testing
@testable import Gachapon

@Test func discordFrameIsLittleEndianOpcodeLengthAndJSON() throws {
    let data = try #require(DiscordPresence.frame(op: 1, json: ["a": 1]))
    let bytes = [UInt8](data)
    #expect(bytes[0..<4] == [1, 0, 0, 0])
    let length = Int(bytes[4]) | Int(bytes[5]) << 8
    #expect(length == data.count - 8)
    let activity = DiscordPresence.activity(since: Date(timeIntervalSince1970: 100), pid: 42)
    let args = try #require(activity["args"] as? [String: Any])
    let inner = try #require(args["activity"] as? [String: Any])
    #expect(activity["cmd"] as? String == "SET_ACTIVITY" && args["pid"] as? Int == 42)
    #expect((inner["timestamps"] as? [String: Int])?["start"] == 100)
}

/// Each game reports under its own verified Discord application, shared by Global and CN.
@Test func discordUsesEachGamesVerifiedApplication() {
    #expect(DiscordPresence.clientID(for: .zzz) == "1257819671114289184")
    #expect(DiscordPresence.clientID(for: .genshin) == "762434991303950386")
    #expect(Set(GameFamily.allCases.map(DiscordPresence.clientID)).count == GameFamily.allCases.count)
}

// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Windows versions explicitly supported by launch preparation.
public enum WineWindowsVersion: String, Sendable {
    case win11
}

/// Which older Wine prefixes of the same edition a new prefix takes missing game data from.
public struct GameDataTransferRequest: Equatable, Sendable {
    public let gameID: String
    public let product: String
    public let installRoot: URL
    public let albumDataDirectory: String?

    public init(gameID: String, product: String, installRoot: URL, albumDataDirectory: String?) {
        self.gameID = gameID
        self.product = product
        self.installRoot = installRoot
        self.albumDataDirectory = albumDataDirectory
    }
}

/// Per-launch prefix state. LaunchPreparation (Task 8) applies this request.
public struct PreparationRequest: Equatable, Sendable {
    public let windowsVersion: WineWindowsVersion?
    public let retina: Bool
    public let steamShim: URL?
    public let dxmtExtras: [String]
    public let nvidiaKeys: Bool
    public let crypt32Native: Bool
    public let starRailFrameRate: StarRailFrameRate?
    public let starRailRegion: Region
    /// Expose DualSense pads as XInput instead of native hidraw devices.
    public let dualSenseAsXInput: Bool
    /// The game's own graphics and screen settings; nil leaves the prefix's game key untouched.
    public let gameGraphics: GameGraphicsRequest?
    public let gameData: GameDataTransferRequest?
    /// The game's `CrossArch.browserMarker`, copied where its login browser still finds it.
    public let browserMarker: URL?

    public init(retina: Bool, steamShim: URL?, dxmtExtras: [String], nvidiaKeys: Bool, crypt32Native: Bool = false,
        starRailFrameRate: StarRailFrameRate? = nil, starRailRegion: Region = .global, windowsVersion: WineWindowsVersion? = nil,
        dualSenseAsXInput: Bool = false, gameGraphics: GameGraphicsRequest? = nil,
        gameData: GameDataTransferRequest? = nil, browserMarker: URL? = nil) {
        self.windowsVersion = windowsVersion
        self.retina = retina; self.steamShim = steamShim
        self.dxmtExtras = dxmtExtras; self.nvidiaKeys = nvidiaKeys
        self.crypt32Native = crypt32Native
        self.starRailFrameRate = starRailFrameRate; self.starRailRegion = starRailRegion
        self.dualSenseAsXInput = dualSenseAsXInput
        self.gameGraphics = gameGraphics
        self.gameData = gameData
        self.browserMarker = browserMarker
    }
}

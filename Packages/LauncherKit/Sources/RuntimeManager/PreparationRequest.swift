// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Windows versions explicitly supported by launch preparation.
public enum WineWindowsVersion: String, Sendable {
    case win11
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

    public init(retina: Bool, steamShim: URL?, dxmtExtras: [String], nvidiaKeys: Bool, crypt32Native: Bool = false,
        starRailFrameRate: StarRailFrameRate? = nil, starRailRegion: Region = .global, windowsVersion: WineWindowsVersion? = nil,
        dualSenseAsXInput: Bool = false, gameGraphics: GameGraphicsRequest? = nil) {
        self.windowsVersion = windowsVersion
        self.retina = retina; self.steamShim = steamShim
        self.dxmtExtras = dxmtExtras; self.nvidiaKeys = nvidiaKeys
        self.crypt32Native = crypt32Native
        self.starRailFrameRate = starRailFrameRate; self.starRailRegion = starRailRegion
        self.dualSenseAsXInput = dualSenseAsXInput
        self.gameGraphics = gameGraphics
    }
}

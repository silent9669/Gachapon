// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import LauncherCore

// Keep source compatibility for clients that import GameLibrary. Shared metadata
// lives below delivery/art/launch so those modules use the same edition registry.
public typealias GameDefinition = LauncherCore.GameDefinition
public typealias GameFamily = LauncherCore.GameFamily
public typealias VoiceOption = LauncherCore.VoiceOption

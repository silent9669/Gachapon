// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import ColorSync
import CoreGraphics
import Foundation

public struct ConnectedDisplay: Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let isMain: Bool
    /// The current mode's refresh rate in Hz; nil when the display doesn't report one.
    public let refreshRate: Double?
    /// The current mode's size in points and in pixels; nil when unknown.
    public let size: DisplaySize?
    public init(id: String, name: String, isMain: Bool, refreshRate: Double? = nil, size: DisplaySize? = nil) {
        self.id = id; self.name = name; self.isMain = isMain; self.refreshRate = refreshRate; self.size = size
    }
}

public struct DisplaySize: Sendable, Equatable, Hashable {
    public let width: Int, height: Int, pixelWidth: Int, pixelHeight: Int
    public init(width: Int, height: Int, pixelWidth: Int, pixelHeight: Int) {
        self.width = width; self.height = height; self.pixelWidth = pixelWidth; self.pixelHeight = pixelHeight
    }
}

public protocol DisplayProbe: Sendable {
    /// Wine numbers the main display first; a failed probe returns an empty list.
    func connectedDisplays() -> [ConnectedDisplay]
}

public struct FixedDisplayProbe: DisplayProbe {
    private let displays: [ConnectedDisplay]
    public init(_ displays: [ConnectedDisplay] = []) { self.displays = displays }
    public func connectedDisplays() -> [ConnectedDisplay] { displays }
}

/// CoreGraphics-only: callers on launch supervision never need the main actor.
/// The app enriches names from NSScreen on the main actor.
public struct SystemDisplayProbe: DisplayProbe {
    package enum DisplayList: Sendable, Equatable { case active, online }
    package typealias Enumeration = @Sendable (DisplayList) -> [(display: ConnectedDisplay, mirrors: Bool)]
    private let enumerate: Enumeration
    public init() { enumerate = Self.systemDisplays }
    package init(enumerate: @escaping Enumeration) { self.enumerate = enumerate }

    // Wine's cocoa_display.m enumerates online displays, including sleeping ones.
    public func connectedDisplays() -> [ConnectedDisplay] { Self.ordered(enumerate(.online)) }

    private static func systemDisplays(_ list: DisplayList) -> [(display: ConnectedDisplay, mirrors: Bool)] {
        let getDisplayList = list == .online ? CGGetOnlineDisplayList : CGGetActiveDisplayList
        var count: UInt32 = 0
        guard getDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard getDisplayList(count, &ids, &count) == .success else { return [] }
        let main = CGMainDisplayID()
        var candidates: [(display: ConnectedDisplay, mirrors: Bool)] = []
        for id in ids.prefix(Int(count)) {
            let mirrors = CGDisplayMirrorsDisplay(id) != kCGNullDirectDisplay
            // Keep the mirror source; only displays mirroring another are skipped.
            if mirrors { continue }
            guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue(),
                let name = CFUUIDCreateString(nil, uuid) else { return [] }
            let mode = CGDisplayCopyDisplayMode(id)
            let refresh = mode.map(\.refreshRate).flatMap { $0 > 0 ? $0 : nil }
            let size = mode.map { DisplaySize(width: $0.width, height: $0.height, pixelWidth: $0.pixelWidth, pixelHeight: $0.pixelHeight) }
            candidates.append((ConnectedDisplay(id: name as String, name: "", isMain: id == main, refreshRate: refresh, size: size), false))
        }
        return candidates
    }

    /// Stable partition: preserve CoreGraphics order among the non-main displays.
    public static func ordered(_ candidates: [(display: ConnectedDisplay, mirrors: Bool)]) -> [ConnectedDisplay] {
        let displays = candidates.filter { !$0.mirrors }.map(\.display)
        return displays.filter(\.isMain) + displays.filter { !$0.isMain }
    }
}

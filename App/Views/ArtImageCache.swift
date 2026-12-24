// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import Observation

/// Decoded art for the visible game, kept in memory so a slide and its highlights button
/// switch together and never show a background whose image is still loading.
@MainActor @Observable final class ArtImageCache {
    private(set) var images: [URL: NSImage] = [:]
    /// Images that couldn't be decoded, so their slides can be skipped as HoYoPlay does.
    private(set) var failed: Set<URL> = []
    @ObservationIgnored private var loading: Set<URL> = []
    private var focuses = UserDefaults.standard.dictionary(forKey: "portraitFocus") as? [String: Double] ?? [:]
    @ObservationIgnored private var focusing: Set<URL> = []

    func image(_ url: URL?) -> NSImage? { url.flatMap { images[$0] } }

    /// Keeps only `urls`, so switching games releases the previous game's images.
    func preload(_ urls: [URL]) {
        let wanted = Set(urls)
        if images.keys.contains(where: { !wanted.contains($0) }) { images = images.filter { wanted.contains($0.key) } }
        loading.formIntersection(wanted)
        if failed.contains(where: { !wanted.contains($0) }) { failed.formIntersection(wanted) }
        warm(urls)
    }

    /// Loads images without evicting anything — every game's highlight thumbnails share
    /// the cache with the selected game's hero slides.
    func warm(_ urls: [URL], portrait: Bool = false) {
        if portrait { findFocus(urls) }
        for url in urls where images[url] == nil && !loading.contains(url) && !failed.contains(url) {
            loading.insert(url)
            Task {
                let image = await Self.load(url)
                // A load that is no longer wanted is dropped rather than repopulating the cache.
                guard loading.remove(url) != nil else { return }
                if let image { images[url] = image } else { failed.insert(url) }
            }
        }
    }

    /// Where the character stands across the image, 0 to 1: HoYoPlay's art is landscape with the
    /// title on one side, so a tall crop from the middle cuts faces in half.
    func focus(_ url: URL?) -> Double? { url.flatMap { focuses[$0.lastPathComponent] } }

    private func findFocus(_ urls: [URL]) {
        for url in urls where focus(url) == nil && focusing.insert(url).inserted {
            Task {
                focuses[url.lastPathComponent] = await PortraitFocus.find(in: url) ?? 0.5
                focusing.remove(url)
                // The art's file names are digests, so a result stays right; old campaigns drop out here.
                UserDefaults.standard.set(focuses.filter { entry in
                    FileManager.default.fileExists(atPath: url.deletingLastPathComponent().appendingPathComponent(entry.key).path)
                }, forKey: "portraitFocus")
            }
        }
    }

    @concurrent private static func load(_ url: URL) async -> NSImage? {
        NSImage(contentsOf: url)
    }
}

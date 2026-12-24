// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI
import Vision

/// Landscape key art filling a tall frame with its character in the middle.
struct PortraitArt: View {
    let image: NSImage
    let focus: Double

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.size
            let scale = max(frame.width / max(image.size.width, 1), frame.height / max(image.size.height, 1))
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            Image(nsImage: image).resizable()
                .frame(width: size.width, height: size.height)
                .offset(x: Self.offset(focus: focus, width: size.width, frame: frame.width))
        }
        .clipped()
    }

    /// Moves the focus to the middle of the frame, but never past an edge of the art.
    nonisolated static func offset(focus: Double, width: Double, frame: Double) -> Double {
        min(0, max(frame - width, frame / 2 - focus * width))
    }
}

/// Finds the character in key art on this Mac: the middle of the foreground in the upper part,
/// where heads are and long hair, weapons and capes pull less.
enum PortraitFocus {
    @concurrent static func find(in url: URL) async -> Double? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              // A small copy is enough to find it and much faster.
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: 1024] as CFDictionary) else { return nil }
        guard let found = try? await GenerateForegroundInstanceMaskRequest().perform(on: image),
              let mask = try? found.generateScaledMask(for: found.allInstances, scaledToImageFrom: ImageRequestHandler(image)) else { return nil }
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent32Float, let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let width = CVPixelBufferGetWidth(mask), stride = CVPixelBufferGetBytesPerRow(mask)
        let columns = (0..<width).map { x in
            Swift.stride(from: 0, to: CVPixelBufferGetHeight(mask) * 3 / 5, by: 4).reduce(0.0) { sum, y in
                sum + Double((base + y * stride).assumingMemoryBound(to: Float32.self)[x])
            }
        }
        return center(columns)
    }

    /// The weighted middle of the columns, 0 to 1. Nil when there's next to nothing.
    static func center(_ columns: [Double]) -> Double? {
        let total = columns.reduce(0, +)
        guard total > Double(columns.count) / 100 else { return nil }
        return columns.enumerated().reduce(0.0) { $0 + (Double($1.offset) + 0.5) * $1.element } / total / Double(columns.count)
    }
}

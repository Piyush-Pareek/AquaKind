import CoreGraphics
import PencilKit
import UIKit

/// RGBA8 pixels (sRGB, premultiplied alpha, top row first) that can travel between threads.
nonisolated struct RGBAImage: Sendable {
    var width: Int
    var height: Int
    var pixels: [UInt8]

    init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height * 4)
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    func makeCGImage() -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// The drawing, flattened to pixels on the main thread, ready for the
/// background work (cleanup, 3D, texture).
nonisolated struct CreationSnapshot: Sendable {
    var art: RGBAImage
    /// Canvas point at the top-left pixel, and pixels per canvas point.
    var origin: CGPoint
    var scale: CGFloat
    /// The colour inside hollow outlines: the first Shape colour the child used.
    var fill: SIMD3<UInt8>

    /// A canvas point in `art` pixels.
    func pixel(for point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - origin.x) * scale, y: (point.y - origin.y) * scale)
    }
}

@MainActor
enum CreationCapture {
    /// Renders the drawing (always in light mode, so colours are exactly as
    /// picked) into an RGBA8 sRGB bitmap. The size adapts to the drawing:
    /// the longer side is at most `maxPixels`.
    static func snapshot(of drawing: PKDrawing, fill: UIColor? = nil, maxPixels: CGFloat = 1600) -> CreationSnapshot? {
        let bounds = drawing.bounds
        guard !bounds.isNull, bounds.width >= 4, bounds.height >= 4 else { return nil }
        let rect = bounds.insetBy(dx: -8, dy: -8)
        let scale = min(4, max(0.25, maxPixels / max(rect.width, rect.height)))

        var rendered: UIImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            rendered = drawing.image(from: rect, scale: scale)
        }
        guard let cg = rendered?.cgImage, cg.width > 0, cg.height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }

        let w = cg.width, h = cg.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }

        let fillColor = fill ?? drawing.strokes.first?.ink.color ?? .white
        return CreationSnapshot(art: RGBAImage(width: w, height: h, pixels: pixels),
                                origin: rect.origin, scale: CGFloat(w) / rect.width,
                                fill: rgb(fillColor))
    }

    static func rgb(_ color: UIColor) -> SIMD3<UInt8> {
        var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
        color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> UInt8 { UInt8(max(0, min(255, (v * 255).rounded()))) }
        return [byte(r), byte(g), byte(b)]
    }
}

/// The child's artwork cut to the cleaned shape: the Shape colour fills
/// hollow outlines, their drawing sits on top, and colours are bled past the
/// edge so the 3D rim never shows a dark halo.
nonisolated enum ArtworkTexture {
    static func make(art: RGBAImage, silhouette: ShapeMask, crop: PixelRect, fill: SIMD3<UInt8>) -> RGBAImage {
        let w = crop.width, h = crop.height
        var out = [UInt8](repeating: 0, count: w * h * 4)
        var known = [Bool](repeating: false, count: w * h)
        let f = SIMD3<Int>(Int(fill.x), Int(fill.y), Int(fill.z))

        for y in 0..<h {
            for x in 0..<w where silhouette[x, y] {
                let sx = crop.x + x, sy = crop.y + y
                var r = 0, g = 0, b = 0, a = 0
                if sx >= 0, sy >= 0, sx < art.width, sy < art.height {
                    let s = (sy * art.width + sx) * 4
                    r = Int(art.pixels[s]); g = Int(art.pixels[s + 1]); b = Int(art.pixels[s + 2]); a = Int(art.pixels[s + 3])
                }
                // Premultiplied "art over fill".
                let o = (y * w + x) * 4
                out[o] = UInt8(min(255, r + f.x * (255 - a) / 255))
                out[o + 1] = UInt8(min(255, g + f.y * (255 - a) / 255))
                out[o + 2] = UInt8(min(255, b + f.z * (255 - a) / 255))
                out[o + 3] = 255
                known[y * w + x] = true
            }
        }

        // Bleed edge colours outward a few pixels (the shape itself doesn't grow).
        for _ in 0..<8 {
            var next = known
            var grown = false
            for y in 0..<h {
                for x in 0..<w where !known[y * w + x] {
                    var sum = SIMD3<Int>(repeating: 0), n = 0
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                        let nx = x + dx, ny = y + dy
                        guard nx >= 0, ny >= 0, nx < w, ny < h, known[ny * w + nx] else { continue }
                        let o = (ny * w + nx) * 4
                        sum &+= SIMD3(Int(out[o]), Int(out[o + 1]), Int(out[o + 2]))
                        n += 1
                    }
                    guard n > 0 else { continue }
                    let o = (y * w + x) * 4
                    out[o] = UInt8(sum.x / n); out[o + 1] = UInt8(sum.y / n); out[o + 2] = UInt8(sum.z / n); out[o + 3] = 255
                    next[y * w + x] = true
                    grown = true
                }
            }
            known = next
            if !grown { break }
        }
        // Anything further out just gets the fill colour.
        for i in 0..<(w * h) where !known[i] {
            out[i * 4] = fill.x; out[i * 4 + 1] = fill.y; out[i * 4 + 2] = fill.z; out[i * 4 + 3] = 255
        }
        return RGBAImage(width: w, height: h, pixels: out)
    }
}

/// Drawing → clean shape → 3D mesh + texture. Pure CPU work: run it off the main thread.
nonisolated enum CreationPipeline {
    struct Output: Sendable {
        var geometry: GeometryData
        var texture: RGBAImage
        /// The silhouette alone, for debugging and the 2D pop-in.
        var silhouette: ShapeMask
    }

    /// - Parameter nose: where the child tapped the nose (art pixels). Creatures
    ///   are turned so the nose faces +x; nil leaves the drawing as it is.
    static func run(_ snapshot: CreationSnapshot, kind: CreationKind, style: CreationStyle = .toy, nose: CGPoint?) -> Output? {
        let art = snapshot.art
        var bits = [Bool](repeating: false, count: art.width * art.height)
        for i in 0..<bits.count { bits[i] = art.pixels[i * 4 + 3] > 40 }
        let raw = ShapeMask(width: art.width, height: art.height, bits: bits)

        // Small enough not to glue spikes and teeth together.
        let close = max(3, max(art.width, art.height) / 160)
        guard let cleaned = SilhouetteProcessor.clean(raw, closeRadius: close, padding: 4) else { return nil }

        var flipped = false
        if kind == .creature, let nose {
            flipped = nose.x < CGFloat(cleaned.crop.x) + CGFloat(cleaned.crop.width) / 2
        }
        guard let geometry = InflationMesher.build(from: cleaned.mask,
                                                   settings: InflationSettings(kind: kind, style: style, flipped: flipped)) else { return nil }
        let texture = ArtworkTexture.make(art: art, silhouette: cleaned.mask, crop: cleaned.crop, fill: snapshot.fill)
        return Output(geometry: geometry, texture: texture, silhouette: cleaned.mask)
    }
}

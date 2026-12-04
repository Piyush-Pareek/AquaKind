import CoreGraphics
import Foundation

/// The child's creature as a clean 2D cut-out: exactly their drawing, with
/// hollow outlines filled, stray specks gone, soft (anti-aliased) edges, and
/// always facing right (head at the right edge), so the swim motion knows
/// which end is the head.
nonisolated struct CreatureCutout: Sendable {
    /// Premultiplied RGBA with transparency outside the creature.
    var image: RGBAImage
    /// The solid shape (same size as `image`).
    var silhouette: ShapeMask
    /// Body height at each column, 0…1 of the image height (left to right).
    /// Lets the motion tell a thin tail from a fat body.
    var thickness: [Float]

    var aspect: CGFloat { CGFloat(image.width) / CGFloat(max(1, image.height)) }

    /// - Parameter nose: where the child tapped the nose, in snapshot pixels.
    ///   A nose on the left mirrors the creature so it faces right.
    static func make(from snapshot: CreationSnapshot, nose: CGPoint?) -> CreatureCutout? {
        let art = snapshot.art
        var bits = [Bool](repeating: false, count: art.width * art.height)
        for i in 0..<bits.count { bits[i] = art.pixels[i * 4 + 3] > 40 }
        let raw = ShapeMask(width: art.width, height: art.height, bits: bits)
        let close = max(3, max(art.width, art.height) / 160)
        guard let cleaned = SilhouetteProcessor.clean(raw, closeRadius: close, padding: 6) else { return nil }

        // Colours: the drawing over the Shape colour, bled past the edge.
        let colour = ArtworkTexture.make(art: art, silhouette: cleaned.mask, crop: cleaned.crop, fill: snapshot.fill)
        let w = colour.width, h = colour.height
        let mask = cleaned.mask

        // Soft edge: alpha is a small blur of the silhouette (no jaggies, no halo).
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                var n = 0
                for dy in -1...1 { for dx in -1...1 where mask[x + dx, y + dy] { n += 1 } }
                guard n > 0 else { continue }
                let a = n * 255 / 9
                let o = (y * w + x) * 4
                out[o] = UInt8(Int(colour.pixels[o]) * a / 255)
                out[o + 1] = UInt8(Int(colour.pixels[o + 1]) * a / 255)
                out[o + 2] = UInt8(Int(colour.pixels[o + 2]) * a / 255)
                out[o + 3] = UInt8(a)
            }
        }
        var image = RGBAImage(width: w, height: h, pixels: out)
        var silhouette = mask

        let facesLeft = nose.map { $0.x < CGFloat(cleaned.crop.x) + CGFloat(w) / 2 } ?? false
        if facesLeft {
            image = mirrored(image)
            silhouette = mirrored(silhouette)
        }

        var thickness = [Float](repeating: 0, count: w)
        for x in 0..<w {
            var top = -1, bottom = -1
            for y in 0..<h where silhouette[x, y] {
                if top < 0 { top = y }
                bottom = y
            }
            thickness[x] = top < 0 ? 0 : Float(bottom - top + 1) / Float(h)
        }
        return CreatureCutout(image: image, silhouette: silhouette, thickness: thickness)
    }

    static func mirrored(_ img: RGBAImage) -> RGBAImage {
        var p = img.pixels
        for y in 0..<img.height {
            for x in 0..<img.width {
                let s = (y * img.width + x) * 4, d = (y * img.width + img.width - 1 - x) * 4
                for c in 0..<4 { p[d + c] = img.pixels[s + c] }
            }
        }
        return RGBAImage(width: img.width, height: img.height, pixels: p)
    }

    static func mirrored(_ m: ShapeMask) -> ShapeMask {
        var out = ShapeMask(width: m.width, height: m.height)
        for y in 0..<m.height { for x in 0..<m.width where m[x, y] { out[m.width - 1 - x, y] = true } }
        return out
    }

    /// Where the tail ends and the body starts (0…1 from the left/tail edge):
    /// the thinnest column in the back half. The swish bends from here.
    var tailRoot: Float {
        let w = thickness.count
        guard w > 4 else { return 0.35 }
        let lo = w / 8, hi = w / 2
        var best = -1
        for x in lo..<hi where thickness[x] > 0 && (best < 0 || thickness[x] < thickness[best]) { best = x }
        guard best >= 0 else { return 0.35 }
        return min(0.5, max(0.18, Float(best) / Float(w)))
    }
}

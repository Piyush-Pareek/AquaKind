import Foundation
import Testing
@testable import AquaKind

@Suite("AquaArt engine: drawing → clean 2D shape")
struct CreationGeometryTests {
    /// A ring (hollow outline) of radius `r` with a small gap, on a `size` canvas.
    private func ring(size: Int = 200, r: Double = 60, thickness: Double = 6, gapDegrees: Double = 8) -> ShapeMask {
        var m = ShapeMask(width: size, height: size)
        let c = Double(size) / 2
        for y in 0..<size {
            for x in 0..<size {
                let dx = Double(x) - c, dy = Double(y) - c
                let d = (dx * dx + dy * dy).squareRoot()
                let angle = atan2(dy, dx) * 180 / .pi
                if abs(d - r) <= thickness / 2 && abs(angle) > gapDegrees / 2 { m[x, y] = true }
            }
        }
        return m
    }

    private func disc(size: Int = 200, r: Double = 60) -> ShapeMask {
        var m = ShapeMask(width: size, height: size)
        let c = Double(size) / 2
        for y in 0..<size {
            for x in 0..<size where (Double(x) - c) * (Double(x) - c) + (Double(y) - c) * (Double(y) - c) <= r * r {
                m[x, y] = true
            }
        }
        return m
    }

    @Test func hollowOutlineWithGapBecomesSolid() throws {
        let result = try #require(SilhouetteProcessor.clean(ring(), closeRadius: 5, padding: 4))
        let area = Double(result.mask.count)
        let expected = Double.pi * 63 * 63
        #expect(abs(area - expected) / expected < 0.08)
        // The middle is filled in.
        #expect(result.mask[result.mask.width / 2, result.mask.height / 2])
    }

    @Test func straySpecksAreDropped() throws {
        var m = disc()
        m[5, 5] = true
        m[6, 5] = true
        let result = try #require(SilhouetteProcessor.clean(m, closeRadius: 2, padding: 4))
        // Cropped to the disc only (diameter 121 + padding), not stretched to the speck.
        #expect(result.mask.width < 140)
        #expect(result.crop.x > 30)
    }

    @Test func emptyDrawingGivesNothing() {
        #expect(SilhouetteProcessor.clean(ShapeMask(width: 50, height: 50)) == nil)
    }
}

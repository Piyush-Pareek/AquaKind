import Foundation

/// Real eyes and a mouth on a fish the child drew freehand. They are
/// separate from the drawing (not painted on), so they can blink and smile
/// while it swims, and the child can drag them anywhere, or take them off
/// if they drew their own.
struct FishFace: Codable, Hashable {
    enum Kind: String, Codable, Hashable { case eye, mouth }

    struct Part: Codable, Hashable, Identifiable {
        var id = UUID()
        var kind: Kind
        /// Where it sits on the cut-out picture (head on the right), 0…1.
        var x: Double
        var y: Double
        /// Eye width, or mouth width, as a share of the picture's height.
        var size: Double
    }

    var parts: [Part] = []

    var isEmpty: Bool { parts.isEmpty }

    /// One eye near the front and a smile at the nose, where most fish
    /// have them. The silhouette says where the body actually is.
    static func suggested(for cutout: CreatureCutout) -> FishFace {
        let mask = cutout.silhouette
        let w = mask.width, h = mask.height
        guard w > 4, h > 4 else { return FishFace() }

        /// Top and bottom of the body in a column (searching backwards for one that has body).
        func span(near fraction: Double) -> (x: Int, top: Int, bottom: Int)? {
            var x = min(w - 1, Int(Double(w) * fraction))
            while x > 0 {
                var top = -1, bottom = -1
                for y in 0..<h where mask[x, y] {
                    if top < 0 { top = y }
                    bottom = y
                }
                if top >= 0, bottom - top > h / 10 { return (x, top, bottom) }
                x -= max(1, w / 60)
            }
            return nil
        }

        guard let eyeCol = span(near: 0.78) else { return FishFace() }
        let eyeH = Double(eyeCol.bottom - eyeCol.top)
        let eyeSize = min(0.24, max(0.09, eyeH / Double(h) * 0.26))
        let eye = Part(kind: .eye,
                       x: Double(eyeCol.x) / Double(w),
                       y: (Double(eyeCol.top) + eyeH * 0.36) / Double(h),
                       size: eyeSize)

        var parts = [eye]
        if let mouthCol = span(near: 0.93) {
            let mouthH = Double(mouthCol.bottom - mouthCol.top)
            // Keep the mouth just inside the nose.
            let x = max(eye.x + eyeSize * 0.6 / max(0.2, Double(w) / Double(h)), Double(mouthCol.x) / Double(w) - 0.03)
            parts.append(Part(kind: .mouth,
                              x: min(0.97, x),
                              y: (Double(mouthCol.top) + mouthH * 0.64) / Double(h),
                              size: eyeSize * 0.95))
        }
        return FishFace(parts: parts)
    }
}

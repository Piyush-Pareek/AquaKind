import Foundation

// AquaGeometry: pure Swift maths, no SwiftUI or RealityKit, so it can run off
// the main thread and be unit-tested on its own.

/// A black-and-white picture: true where the child's creation is.
/// Row-major, y goes down (like the canvas).
nonisolated struct ShapeMask: Sendable, Equatable {
    var width: Int
    var height: Int
    var bits: [Bool]

    init(width: Int, height: Int, bits: [Bool]) {
        precondition(bits.count == width * height)
        self.width = width
        self.height = height
        self.bits = bits
    }

    init(width: Int, height: Int, fill: Bool = false) {
        self.init(width: width, height: height, bits: Array(repeating: fill, count: width * height))
    }

    subscript(x: Int, y: Int) -> Bool {
        get { x >= 0 && y >= 0 && x < width && y < height && bits[y * width + x] }
        set { bits[y * width + x] = newValue }
    }

    var count: Int { bits.reduce(0) { $0 + ($1 ? 1 : 0) } }
}

/// A rectangle in mask pixels (may reach past the original picture's edges).
nonisolated struct PixelRect: Sendable, Equatable {
    var x: Int
    var y: Int
    var width: Int
    var height: Int
}

/// Fixes a child's drawing before it becomes 3D: closes small gaps in the
/// outline, fills hollow outlines in, drops stray specks and crops tightly.
nonisolated enum SilhouetteProcessor {
    struct Result: Sendable, Equatable {
        /// The solid shape, cropped, with `padding` empty pixels all round.
        var mask: ShapeMask
        /// Where `mask` sits in the original picture.
        var crop: PixelRect
    }

    /// - Parameters:
    ///   - closeRadius: gaps up to about twice this (in pixels) get sealed.
    ///   - minFraction: pieces smaller than this share of the whole are specks.
    ///   - padding: empty border kept around the shape.
    /// - Returns: nil when nothing is left (an empty or nearly empty drawing).
    static func clean(_ raw: ShapeMask, closeRadius: Int = 5, minFraction: Double = 0.03, padding: Int = 4) -> Result? {
        guard raw.width > 0, raw.height > 0 else { return nil }
        // Pad first so closing and flood fill never touch the picture's edge.
        let pad = closeRadius + padding + 1
        var mask = padded(raw, by: pad)
        if closeRadius > 0 {
            mask = erode(dilate(mask, radius: closeRadius), radius: closeRadius)
        }
        mask = fillHoles(mask)
        mask = keepBigPieces(mask, minFraction: minFraction)
        guard let box = bounds(of: mask) else { return nil }

        let crop = PixelRect(x: box.x - padding, y: box.y - padding,
                             width: box.width + 2 * padding, height: box.height + 2 * padding)
        var out = ShapeMask(width: crop.width, height: crop.height)
        for y in 0..<crop.height {
            for x in 0..<crop.width where mask[crop.x + x, crop.y + y] {
                out[x, y] = true
            }
        }
        return Result(mask: out, crop: PixelRect(x: crop.x - pad, y: crop.y - pad,
                                                 width: crop.width, height: crop.height))
    }

    // MARK: Steps

    static func padded(_ m: ShapeMask, by p: Int) -> ShapeMask {
        var out = ShapeMask(width: m.width + 2 * p, height: m.height + 2 * p)
        for y in 0..<m.height {
            for x in 0..<m.width where m.bits[y * m.width + x] {
                out[x + p, y + p] = true
            }
        }
        return out
    }

    /// Square dilation, done as a row pass then a column pass (fast at any radius).
    static func dilate(_ m: ShapeMask, radius r: Int) -> ShapeMask {
        let w = m.width, h = m.height
        var rows = ShapeMask(width: w, height: h)
        var line = [Int](repeating: 0, count: max(w, h) + 1)
        for y in 0..<h {
            line[0] = 0
            for x in 0..<w { line[x + 1] = line[x] + (m.bits[y * w + x] ? 1 : 0) }
            for x in 0..<w {
                let lo = max(0, x - r), hi = min(w, x + r + 1)
                rows.bits[y * w + x] = line[hi] - line[lo] > 0
            }
        }
        var out = ShapeMask(width: w, height: h)
        for x in 0..<w {
            line[0] = 0
            for y in 0..<h { line[y + 1] = line[y] + (rows.bits[y * w + x] ? 1 : 0) }
            for y in 0..<h {
                let lo = max(0, y - r), hi = min(h, y + r + 1)
                out.bits[y * w + x] = line[hi] - line[lo] > 0
            }
        }
        return out
    }

    static func erode(_ m: ShapeMask, radius r: Int) -> ShapeMask {
        let inverted = ShapeMask(width: m.width, height: m.height, bits: m.bits.map { !$0 })
        let grown = dilate(inverted, radius: r)
        return ShapeMask(width: m.width, height: m.height, bits: grown.bits.map { !$0 })
    }

    /// Everything the outside can't reach (by flooding in from the border) is inside.
    static func fillHoles(_ m: ShapeMask) -> ShapeMask {
        let w = m.width, h = m.height
        var outside = [Bool](repeating: false, count: w * h)
        var stack: [Int] = []
        func push(_ i: Int) {
            if !m.bits[i] && !outside[i] { outside[i] = true; stack.append(i) }
        }
        for x in 0..<w { push(x); push((h - 1) * w + x) }
        for y in 0..<h { push(y * w); push(y * w + w - 1) }
        while let i = stack.popLast() {
            let x = i % w, y = i / w
            if x > 0 { push(i - 1) }
            if x < w - 1 { push(i + 1) }
            if y > 0 { push(i - w) }
            if y < h - 1 { push(i + w) }
        }
        return ShapeMask(width: w, height: h, bits: outside.map { !$0 })
    }

    /// Keeps connected pieces at least `minFraction` of the total (and always the biggest).
    static func keepBigPieces(_ m: ShapeMask, minFraction: Double) -> ShapeMask {
        let w = m.width, h = m.height
        var label = [Int32](repeating: -1, count: w * h)
        var sizes: [Int] = []
        var stack: [Int] = []
        for start in 0..<(w * h) where m.bits[start] && label[start] < 0 {
            let id = Int32(sizes.count)
            var size = 0
            label[start] = id
            stack.append(start)
            while let i = stack.popLast() {
                size += 1
                let x = i % w, y = i / w
                for n in [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < h - 1 ? i + w : -1]
                where n >= 0 && m.bits[n] && label[n] < 0 {
                    label[n] = id
                    stack.append(n)
                }
            }
            sizes.append(size)
        }
        guard let biggest = sizes.indices.max(by: { sizes[$0] < sizes[$1] }) else { return m }
        let total = sizes.reduce(0, +)
        let keep = sizes.indices.map { $0 == biggest || Double(sizes[$0]) >= minFraction * Double(total) }
        return ShapeMask(width: w, height: h, bits: label.map { $0 >= 0 && keep[Int($0)] })
    }

    static func bounds(of m: ShapeMask) -> PixelRect? {
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        for y in 0..<m.height {
            for x in 0..<m.width where m.bits[y * m.width + x] {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        return PixelRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }
}

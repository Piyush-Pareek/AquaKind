import PencilKit
import SwiftUI
import UIKit

// The paint bucket for "Draw your own": tap inside a closed shape and it
// fills with colour, under the lines (like a colouring book). Fills live in
// their own layer under the PencilKit strokes.

/// Finds the area to fill. Pure maths: runs off the main thread.
nonisolated enum FloodFill {
    /// - Parameters:
    ///   - lines: how solid the drawn lines are at each pixel (0…255), top row first.
    ///   - grow: pixels the area spreads under the lines, so no white rim shows.
    /// - Returns: the area as a mask, or nil when the tap is on a line or the
    ///   shape isn't closed (the colour would spill out over the whole page).
    static func region(lines: [UInt8], width w: Int, height h: Int, seed: (x: Int, y: Int), grow: Int = 2) -> [Bool]? {
        guard w > 2, h > 2, seed.x > 0, seed.y > 0, seed.x < w - 1, seed.y < h - 1 else { return nil }
        let solid: UInt8 = 90
        let start = seed.y * w + seed.x
        guard lines[start] < solid else { return nil }
        var mask = [Bool](repeating: false, count: w * h)
        var stack = [start]
        mask[start] = true
        while let i = stack.popLast() {
            let x = i % w, y = i / w
            if x == 0 || y == 0 || x == w - 1 || y == h - 1 { return nil }
            for n in [i - 1, i + 1, i - w, i + w] where !mask[n] && lines[n] < solid {
                mask[n] = true
                stack.append(n)
            }
        }
        for _ in 0..<grow {
            var next = mask
            for i in 0..<mask.count where mask[i] {
                let x = i % w, y = i / w
                if x > 0 { next[i - 1] = true }
                if x < w - 1 { next[i + 1] = true }
                if y > 0 { next[i - w] = true }
                if y < h - 1 { next[i + w] = true }
            }
            mask = next
        }
        return mask
    }
}

/// The fills, in the order they were poured, and the picture they make.
@MainActor
final class FillLayer {
    struct Op {
        var mask: [Bool]
        var color: UInt32
        var bounds: CGRect
    }

    private(set) var width = 0
    private(set) var height = 0
    private(set) var ops: [Op] = []
    private(set) var image: CGImage?
    private var pixels: [UInt8] = []
    /// Colours saved from before (a drawing opened again to edit): they sit
    /// under everything poured now.
    private(set) var base: CGImage?
    private var basePixels: [UInt8]?
    private var baseBounds: CGRect?

    var isEmpty: Bool { ops.isEmpty && base == nil }

    /// Where any colour is, in canvas points.
    var bounds: CGRect? {
        var all: CGRect? = baseBounds
        for op in ops { all = all?.union(op.bounds) ?? op.bounds }
        return all
    }

    /// The page size changed: old fills no longer line up, so they go
    /// (saved colours are fitted to the new size).
    func fit(width w: Int, height h: Int) {
        guard w != width || h != height else { return }
        width = w
        height = h
        ops = []
        rasteriseBase()
        recomposite()
    }

    /// Puts saved colours under the page (nil takes them away).
    func setBase(_ image: CGImage?) {
        base = image
        rasteriseBase()
        recomposite()
    }

    private func rasteriseBase() {
        basePixels = nil
        baseBounds = nil
        guard let base, width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
        var px = [UInt8](repeating: 0, count: width * height * 4)
        let ok = px.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(base, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard ok else { return }
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where px[(y * width + x) * 4 + 3] > 0 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        basePixels = px
        if maxX >= 0 { baseBounds = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1) }
    }

    /// All the colour as a picture, to save with the drawing.
    var pngData: Data? { image.flatMap { UIImage(cgImage: $0).pngData() } }

    func add(mask: [Bool], color: UInt32) {
        guard mask.count == width * height else { return }
        var minX = width, minY = height, maxX = -1, maxY = -1
        for i in 0..<mask.count where mask[i] {
            let x = i % width, y = i / width
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
        guard maxX >= 0 else { return }
        let op = Op(mask: mask, color: color,
                    bounds: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))
        ops.append(op)
        paint(op)
        makeImage()
    }

    func removeLast() {
        guard !ops.isEmpty else { return }
        ops.removeLast()
        recomposite()
    }

    func replace(with saved: [Op]) {
        ops = saved
        recomposite()
    }

    private func recomposite() {
        pixels = basePixels ?? [UInt8](repeating: 0, count: max(0, width * height * 4))
        for op in ops { paint(op) }
        makeImage()
    }

    private func paint(_ op: Op) {
        let r = UInt8((op.color >> 16) & 0xFF), g = UInt8((op.color >> 8) & 0xFF), b = UInt8(op.color & 0xFF)
        for i in 0..<op.mask.count where op.mask[i] {
            let o = i * 4
            pixels[o] = r; pixels[o + 1] = g; pixels[o + 2] = b; pixels[o + 3] = 255
        }
    }

    private func makeImage() {
        image = (ops.isEmpty && base == nil) || width == 0 ? nil : RGBAImage(width: width, height: height, pixels: pixels).makeCGImage()
    }
}

// MARK: - Drawing + fills → picture

@MainActor
enum PageCapture {
    /// How solid the drawn lines are at each canvas point (for the paint bucket).
    static func lineAlpha(of drawing: PKDrawing, size: CGSize) -> [UInt8]? {
        let w = Int(size.width), h = Int(size.height)
        guard w > 2, h > 2, let rgba = rgba(of: renderLines(drawing, rect: CGRect(x: 0, y: 0, width: w, height: h), scale: 1),
                                            width: w, height: h) else { return nil }
        var alpha = [UInt8](repeating: 0, count: w * h)
        for i in 0..<(w * h) { alpha[i] = rgba[i * 4 + 3] }
        return alpha
    }

    /// The whole picture (fills under lines), cropped to what's drawn, ready
    /// to become a cut-out. Anything left unfilled inside the outline stays
    /// white, like paper.
    static func snapshot(of drawing: PKDrawing, fills: FillLayer, canvas: CGSize, maxPixels: CGFloat = 1024) -> CreationSnapshot? {
        var content = drawing.bounds.isNull ? nil : drawing.bounds
        if let filled = fills.bounds { content = content.map { $0.union(filled) } ?? filled }
        guard let content, content.width >= 4, content.height >= 4 else { return nil }
        let rect = content.insetBy(dx: -8, dy: -8)
        let scale = min(3, max(0.25, maxPixels / max(rect.width, rect.height)))

        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let lines = renderLines(drawing, rect: rect, scale: scale)
        let picture = UIGraphicsImageRenderer(size: rect.size, format: format).image { _ in
            if let fill = fills.image {
                UIImage(cgImage: fill).draw(in: CGRect(x: -rect.minX, y: -rect.minY,
                                                       width: CGFloat(fills.width), height: CGFloat(fills.height)))
            }
            lines?.draw(in: CGRect(origin: .zero, size: rect.size))
        }
        guard let cg = picture.cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard let pixels = rgba(of: picture, width: w, height: h) else { return nil }
        return CreationSnapshot(art: RGBAImage(width: w, height: h, pixels: pixels),
                                origin: rect.origin, scale: CGFloat(w) / rect.width,
                                fill: [255, 255, 255])
    }

    /// Lines only, in light mode (so colours are exactly as picked).
    private static func renderLines(_ drawing: PKDrawing, rect: CGRect, scale: CGFloat) -> UIImage? {
        var image: UIImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: rect, scale: scale)
        }
        return image
    }

    /// RGBA8, premultiplied, top row first, at exactly width × height.
    private static func rgba(of image: UIImage?, width w: Int, height h: Int) -> [UInt8]? {
        guard let cg = image?.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let ok = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? pixels : nil
    }
}

// MARK: - Outlines to start from

/// A ready outline dropped onto the page as thin grey lines: trace it,
/// fill it with the bucket, or draw over it.
enum StarterOutline: Hashable, Identifiable {
    case fish(FishShape)
    case plant(PlantKind)
    case decor(DecorOutline)
    /// A theme's starter piece (a star, a bell…): a shape to build on, not a finished fish.
    case piece(ThemePiece)

    var id: String {
        switch self {
        case .fish(let s): "fish.\(s.rawValue)"
        case .plant(let k): "plant.\(k.rawValue)"
        case .decor(let d): "decor.\(d.rawValue)"
        case .piece(let p): "piece.\(p.rawValue)"
        }
    }

    var title: String {
        switch self {
        case .fish(let s): s.title
        case .plant(let k): k.title
        case .decor(let d): d.title
        case .piece(let p): p.title
        }
    }

    static func all(for category: ArtCategory) -> [StarterOutline] {
        switch category {
        case .fish: FishShape.allCases.map { .fish($0) }
        case .plant: PlantKind.allCases.map { .plant($0) }
        case .decor: DecorOutline.allCases.map { .decor($0) }
        }
    }

    /// The outline in its own coordinates, and the box it sits in.
    private var shape: (path: Path, box: CGRect) {
        switch self {
        case .fish(let s):
            var p = Path()
            for part in [BubblesFishView.tail, BubblesFishView.topFin, BubblesFishView.bottomFin,
                         BubblesFishView.body, BubblesFishView.sideFin] { p.addPath(part) }
            let stretch = CGAffineTransform(scaleX: s.stretch.width, y: s.stretch.height)
            return (p.applying(stretch), BubblesFishView.box.applying(stretch))
        case .plant(let k):
            var p = Path()
            for stem in PlantShapes.stems(for: k) { p.addPath(stem) }
            p.addPath(PlantShapes.shape(of: .leaves, for: k))
            p.addPath(PlantShapes.shape(of: .tips, for: k))
            return (p, PlantView.box)
        case .decor(let d):
            var p = Path()
            for part in d.parts { p.addPath(DecorShapes.shape(of: part, for: d)) }
            p.addPath(DecorShapes.details(for: d))
            return (p, DecorOutlineView.box)
        case .piece(let piece):
            return (piece.path, ThemePiece.box)
        }
    }

    /// A small picture for the outline tray.
    @ViewBuilder
    var thumbnail: some View {
        switch self {
        case .fish(let s):
            BubblesFishView(paint: FishPaint(), scale: 0.28)
                .scaleEffect(x: s.stretch.width, y: s.stretch.height)
        case .plant(let k):
            PlantView(kind: k, paint: PlantPaint(), scale: 0.13)
        case .decor(let d):
            DecorOutlineView(outline: d, paint: [:], scale: 0.2)
        case .piece(let piece):
            piece.path
                .applying(CGAffineTransform(scaleX: 0.36, y: 0.36))
                .stroke(Color(hex: 0x8A97A8), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round, dash: [2, 5]))
                .frame(width: 72, height: 72)
        }
    }

    /// The outline fitted into the page, as a path (drawn dotted, as a guide).
    func guidePath(in page: CGSize) -> Path {
        let (path, box) = shape
        let k = min(page.width * 0.62 / box.width, page.height * 0.72 / box.height)
        let fitted = CGAffineTransform(translationX: page.width / 2 - box.midX * k, y: page.height / 2 - box.midY * k)
            .scaledBy(x: k, y: k)
        return path.applying(fitted)
    }

    /// The outline as PencilKit strokes, fitted into the page.
    func strokes(in page: CGSize) -> [PKStroke] {
        let (path, box) = shape
        let k = min(page.width * 0.62 / box.width, page.height * 0.72 / box.height)
        let fitted = CGAffineTransform(translationX: page.width / 2 - box.midX * k, y: page.height / 2 - box.midY * k)
            .scaledBy(x: k, y: k)
        return PathStrokes.strokes(from: path.applying(fitted), color: UIColor(hex: 0x5F6B78), width: 4)
    }
}

/// Turns a path into pen strokes (curves sampled into short steps).
enum PathStrokes {
    static func strokes(from path: Path, color: UIColor, width: CGFloat) -> [PKStroke] {
        var result: [PKStroke] = []
        var points: [CGPoint] = []
        var start = CGPoint.zero
        var current = CGPoint.zero

        func add(_ p: CGPoint) {
            // Short steps, so PencilKit's smoothing keeps corners and straight lines true.
            let d = hypot(p.x - current.x, p.y - current.y)
            let steps = max(1, Int(d / 5))
            for i in 1...steps {
                let t = CGFloat(i) / CGFloat(steps)
                points.append(CGPoint(x: current.x + (p.x - current.x) * t, y: current.y + (p.y - current.y) * t))
            }
            current = p
        }
        func finish() {
            if points.count > 1 { result.append(stroke(points, color: color, width: width)) }
            points = []
        }

        path.forEach { element in
            switch element {
            case .move(let to):
                finish()
                points = [to]
                start = to
                current = to
            case .line(let to):
                add(to)
            case .quadCurve(let to, let c):
                let from = current
                for i in 1...12 {
                    let t = CGFloat(i) / 12, u = 1 - t
                    add(CGPoint(x: u * u * from.x + 2 * u * t * c.x + t * t * to.x,
                                y: u * u * from.y + 2 * u * t * c.y + t * t * to.y))
                }
            case .curve(let to, let c1, let c2):
                let from = current
                for i in 1...16 {
                    let t = CGFloat(i) / 16, u = 1 - t
                    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    add(CGPoint(x: a * from.x + b * c1.x + c * c2.x + d * to.x,
                                y: a * from.y + b * c1.y + c * c2.y + d * to.y))
                }
            case .closeSubpath:
                add(start)
                finish()
            }
        }
        finish()
        return result
    }

    private static func stroke(_ points: [CGPoint], color: UIColor, width: CGFloat) -> PKStroke {
        let controlPoints = points.enumerated().map { i, p in
            PKStrokePoint(location: p, timeOffset: TimeInterval(i) * 0.005, size: CGSize(width: width, height: width),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.pen, color: color),
                        path: PKStrokePath(controlPoints: controlPoints, creationDate: Date()))
    }
}

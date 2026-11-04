import PencilKit
import SwiftUI

// Bubbles and the small fish, drawn from the same SVG paths as the prototype.
// Coordinates are the SVG's own, with the fish's centre at (0, 0).

// MARK: - Bubbles (the hero fish)

struct BubblesFishView: View {
    enum Mood { case normal, giggle, sad, worried }
    /// What to draw. Aqua Art puts the live PencilKit canvas between the two:
    /// the fish (colours + dotted guide lines) underneath, and only the face on
    /// top, so the child's strokes always sit over the guide, like tracing.
    /// `skin` is the painting without the face: the texture wrapped onto the
    /// 3D fish, which has real eyes and a mouth.
    enum Layer { case full, faceOnly, skin }

    var paint: FishPaint
    /// Free brush strokes, as saved in `Fish.strokes`.
    var strokes: Data? = nil
    /// Clean, solid outline once the child has traced it (or tapped
    /// "Colour me!"); a dotted guide to trace until then.
    var outlineDone = false
    var mood: Mood = .normal
    /// 1 = the size in the prototype's home screen.
    var scale: CGFloat = 1
    /// Animates the tail wag. Pass a time value; 0 keeps the tail still.
    var time: Double = 0
    var layer: Layer = .full
    /// Where the eyes look, in the fish's SVG coordinates (nil = straight ahead).
    var lookAt: CGPoint? = nil
    /// Eye closed for a blink.
    var blink = false
    /// A colour spreading out like ink in water (Aqua Art's Fill tool).
    var splash: Splash? = nil

    struct Splash: Equatable {
        var part: FishPaint.Part
        var color: UInt32
        /// Where the finger tapped, in SVG coordinates.
        var origin: CGPoint
        /// 0 = just tapped, 1 = the part is fully covered.
        var progress: Double
    }
    /// The drawing spans x -165…105 and y -120…110 in SVG units.
    /// Brush strokes are stored in this same box, so the saved image lines up
    /// with the outline exactly (and later becomes the 3D fish's texture).
    nonisolated static let box = CGRect(x: -165, y: -120, width: 270, height: 230)

    /// Still white, like Bubbles after the rain.
    private var isBlank: Bool { paint.isBlank && strokes == nil }

    var body: some View {
        let strokeImage = strokes.flatMap(StrokeArt.image(for:))
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -Self.box.minX, y: -Self.box.minY)
            let art = strokeImage.map { context.resolve(Image(uiImage: $0)) }
            switch layer {
            case .full: drawFull(in: &context, art: art)
            case .faceOnly: drawFace(in: &context)
            case .skin: drawFull(in: &context, art: art, face: false)
            }
        }
        .frame(width: Self.box.width * scale, height: Self.box.height * scale)
        .saturation(mood == .sad ? 0.45 : 1)
        .accessibilityElement()
        .accessibilityLabel(isBlank ? "Bubbles the fish, still white" : "Bubbles the fish")
    }

    // MARK: Drawing

    /// The whole outline is a dotted guide until the child earns the clean one.
    /// Filling colour or brushing never draws it for them.
    private func line(for part: FishPaint.Part, width: CGFloat = Theme.outline) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: outlineDone ? [] : [12, 9])
    }

    private var tailAngle: Angle { .degrees(sin(time * 5) * 7) }

    private func fill(_ part: FishPaint.Part) -> GraphicsContext.Shading {
        .color(paint.color(for: part) ?? .white)
    }

    private func drawFull(in context: inout GraphicsContext, art: GraphicsContext.ResolvedImage?, face: Bool = true) {
        let ink = GraphicsContext.Shading.color(Theme.ink)

        // 1. Tail, wagging around where it meets the body: colour, outline
        //    (stopping at the body), then the child's strokes on top.
        context.drawLayer { tail in
            tail.rotate(by: tailAngle, around: CGPoint(x: -80, y: 0))
            tail.fill(Self.tail, with: fill(.tail))
            if let splash, splash.part == .tail { drawSplash(splash, in: &tail) }
            tail.drawLayer { l in
                l.clip(to: Self.body, options: .inverse)
                l.stroke(Self.tail, with: ink, style: line(for: .tail))
            }
            if let art {
                tail.drawLayer { l in
                    l.clip(to: Self.tailArtRegion)
                    l.draw(art, in: Self.box)
                }
            }
        }

        // 2. Colours: fins, body, stripes, side fin.
        context.fill(Self.topFin, with: fill(.fins))
        context.fill(Self.bottomFin, with: fill(.fins))
        context.fill(Self.body, with: fill(.body))
        if let stripe = paint.color(for: .stripe) {
            context.drawLayer { l in
                l.clip(to: Self.body)
                l.fill(Path(Self.stripeA), with: .color(stripe))
                l.fill(Path(Self.stripeB), with: .color(stripe))
            }
        }
        context.fill(Self.sideFin, with: fill(.sideFin))
        if let splash, splash.part != .tail { drawSplash(splash, in: &context) }
        if paint.color(for: .body) != nil {
            context.fill(Path(ellipseIn: CGRect(x: 24, y: 6, width: 20, height: 20)), with: .color(Theme.blush.opacity(0.35)))
        }

        // 3. Outlines: solid where filled, dotted guide where not.
        drawOutlines(in: &context)

        // 4. The child's strokes over the guide lines (a little past the edge,
        //    so lines traced right on the outline stay whole).
        if let art {
            context.drawLayer { l in
                l.clip(to: Self.bodyArtRegion)
                l.draw(art, in: Self.box)
            }
        }

        // 5. Face always on top.
        if face { drawFace(in: &context) }
    }
    /// The new colour grows from the tap as a wobbly blob, with droplets
    /// racing ahead and a shiny ripple on its edge, kept inside the part.
    private func drawSplash(_ splash: Splash, in context: inout GraphicsContext) {
        let region = Self.splashRegion(for: splash.part, stripesPainted: paint.color(for: .stripe) != nil)
        let p = splash.progress
        let eased = 1 - pow(1 - p, 3)            // fast start, gentle finish
        let radius = 260 * eased
        let color = Color(hex: splash.color)
        let o = splash.origin

        context.drawLayer { layer in
            layer.clip(to: region)

            // The wobbly ink blob
            var blob = Path()
            let points = 56
            for i in 0...points {
                let a = Double(i) / Double(points) * 2 * .pi
                let wobble = 1 + 0.07 * sin(a * 5 + p * 14) + 0.04 * sin(a * 9 - p * 9)
                let r = radius * wobble
                let point = CGPoint(x: o.x + cos(a) * r, y: o.y + sin(a) * r)
                if i == 0 { blob.move(to: point) } else { blob.addLine(to: point) }
            }
            blob.closeSubpath()
            layer.fill(blob, with: .color(color))

            // A shiny ripple on the edge that fades as it spreads
            layer.stroke(blob, with: .color(.white.opacity(0.45 * (1 - p))), lineWidth: 6)

            // Little droplets racing ahead of the edge
            for i in 0..<12 {
                let a = Double(i) * 0.53 + 0.4
                let ahead = radius * (1.06 + 0.1 * sin(Double(i) * 1.7))
                let size = 7 * (1 - p) + 2
                let drop = CGRect(x: o.x + cos(a) * ahead - size / 2, y: o.y + sin(a) * ahead - size / 2,
                                  width: size, height: size)
                layer.fill(Path(ellipseIn: drop), with: .color(color))
            }
        }
    }

    /// Exactly the area a part covers, so a splash never spills onto
    /// another part (or over the stripes and side fin sitting on the body).
    static func splashRegion(for part: FishPaint.Part, stripesPainted: Bool) -> Path {
        let stripes = Path(stripeA).union(Path(stripeB))
        switch part {
        case .tail:
            return tail.subtracting(body)
        case .fins:
            return topFin.union(bottomFin).subtracting(body)
        case .body:
            let bodyOnly = body.subtracting(sideFin)
            return stripesPainted ? bodyOnly.subtracting(stripes) : bodyOnly
        case .stripe:
            return stripes.intersection(body).subtracting(sideFin)
        case .sideFin:
            return sideFin
        }
    }

    private func drawOutlines(in context: inout GraphicsContext) {
        let ink = GraphicsContext.Shading.color(Theme.ink)
        // Fin outlines stop at the body, so no line cuts across it.
        context.drawLayer { l in
            l.clip(to: Self.body, options: .inverse)
            l.stroke(Self.topFin, with: ink, style: line(for: .fins))
            l.stroke(Self.bottomFin, with: ink, style: line(for: .fins))
        }
        context.stroke(Self.body, with: ink, style: line(for: .body))
        context.stroke(Self.sideFin, with: ink, style: line(for: .sideFin, width: 3.5))
    }

    private func drawFace(in context: inout GraphicsContext) {
        let ink = Theme.ink
        let eyeCentre = CGPoint(x: 45, y: -18)
        let eye = Path(ellipseIn: CGRect(x: 24, y: -39, width: 42, height: 42))
        context.fill(eye, with: .color(.white))
        context.stroke(eye, with: .color(ink), lineWidth: Theme.outline)

        if mood == .giggle {
            // Happy closed eye: ^
            var arc = Path()
            arc.move(to: CGPoint(x: 34, y: -12))
            arc.addQuadCurve(to: CGPoint(x: 58, y: -12), control: CGPoint(x: 46, y: -30))
            context.stroke(arc, with: .color(ink), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        } else if blink {
            // Blink: a closed lid
            var lid = Path()
            lid.move(to: CGPoint(x: 31, y: -16))
            lid.addQuadCurve(to: CGPoint(x: 59, y: -16), control: CGPoint(x: 45, y: -9))
            context.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        } else {
            // The pupil looks towards `lookAt`, but never leaves the eye.
            var offset = CGPoint(x: 5, y: 2)
            if let lookAt {
                let dx = lookAt.x - eyeCentre.x, dy = lookAt.y - eyeCentre.y
                let distance = max(1, hypot(dx, dy))
                let reach = min(9, distance / 5)
                offset = CGPoint(x: dx / distance * reach, y: dy / distance * reach)
            }
            let pupil = CGPoint(x: eyeCentre.x + offset.x, y: eyeCentre.y + offset.y)
            context.fill(Path(ellipseIn: CGRect(x: pupil.x - 10, y: pupil.y - 10, width: 20, height: 20)), with: .color(ink))
            context.fill(Path(ellipseIn: CGRect(x: pupil.x, y: pupil.y - 9, width: 8, height: 8)), with: .color(.white))
        }

        if mood == .worried {
            // A worried eyebrow
            var brow = Path()
            brow.move(to: CGPoint(x: 27, y: -50))
            brow.addLine(to: CGPoint(x: 58, y: -45))
            context.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        }

        // Mouth
        switch mood {
        case .giggle:
            var smile = Path()
            smile.move(to: CGPoint(x: 56, y: 24))
            smile.addQuadCurve(to: CGPoint(x: 82, y: 24), control: CGPoint(x: 69, y: 44))
            smile.closeSubpath()
            context.fill(smile, with: .color(ink))
        case .worried, .sad:
            var frown = Path()
            frown.move(to: CGPoint(x: 60, y: 34))
            frown.addQuadCurve(to: CGPoint(x: 78, y: 32), control: CGPoint(x: 69, y: 24))
            context.stroke(frown, with: .color(ink), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case .normal:
            context.fill(Path(ellipseIn: CGRect(x: 61, y: 22, width: 14, height: 16)), with: .color(ink))
        }
    }

    // MARK: Which part is at a point? (Aqua Art's Fill tool)

    /// The paintable part under a point in the fish's SVG coordinates, or nil.
    nonisolated static func part(at p: CGPoint) -> FishPaint.Part? {
        if sideFin.contains(p) { return .sideFin }
        if body.contains(p) {
            return stripeA.contains(p) || stripeB.contains(p) ? .stripe : .body
        }
        if topFin.contains(p) || bottomFin.contains(p) { return .fins }
        if tail.contains(p) { return .tail }
        return nil
    }

    // MARK: Paths (straight from the SVG)

    nonisolated static let tail: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -80, y: 0))
        p.addCurve(to: CGPoint(x: -160, y: -58), control1: CGPoint(x: -110, y: -20), control2: CGPoint(x: -140, y: -62))
        p.addCurve(to: CGPoint(x: -160, y: 58), control1: CGPoint(x: -150, y: -20), control2: CGPoint(x: -150, y: 20))
        p.addCurve(to: CGPoint(x: -80, y: 0), control1: CGPoint(x: -140, y: 62), control2: CGPoint(x: -110, y: 20))
        p.closeSubpath()
        return p
    }()

    nonisolated static let bottomFin: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -14, y: 60))
        p.addQuadCurve(to: CGPoint(x: 40, y: 62), control: CGPoint(x: 6, y: 104))
        p.closeSubpath()
        return p
    }()

    nonisolated static let topFin: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -44, y: -58))
        p.addCurve(to: CGPoint(x: 46, y: -60), control1: CGPoint(x: -24, y: -118), control2: CGPoint(x: 30, y: -112))
        p.closeSubpath()
        return p
    }()

    nonisolated static let body = Path(ellipseIn: CGRect(x: -95, y: -70, width: 190, height: 140))

    nonisolated static let sideFin: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 6, y: 18))
        p.addCurve(to: CGPoint(x: -40, y: 50), control1: CGPoint(x: -14, y: 22), control2: CGPoint(x: -32, y: 36))
        p.addCurve(to: CGPoint(x: 6, y: 18), control1: CGPoint(x: -18, y: 52), control2: CGPoint(x: 0, y: 42))
        p.closeSubpath()
        return p
    }()

    nonisolated static let stripeA = CGRect(x: -52, y: -80, width: 24, height: 160)
    nonisolated static let stripeB = CGRect(x: -12, y: -80, width: 18, height: 160)

    nonisolated static let bodyAndFins: Path = body.union(topFin).union(bottomFin)

    /// The whole fish shape. Aqua Art masks the brush canvas with it.
    nonisolated static let silhouette: Path = bodyAndFins.union(tail)

    /// How far strokes may go past the outline (same as Aqua Art's canvas mask),
    /// so a line traced on the edge isn't cut in half.
    nonisolated static let artPadding: CGFloat = 10

    /// Where saved strokes show on the body and fins.
    nonisolated static let bodyArtRegion: Path =
        bodyAndFins.union(bodyAndFins.strokedPath(StrokeStyle(lineWidth: artPadding * 2, lineJoin: .round)))

    /// Where saved strokes show on the tail (drawn with the wagging tail).
    nonisolated static let tailArtRegion: Path =
        tail.union(tail.strokedPath(StrokeStyle(lineWidth: artPadding * 2, lineJoin: .round))).subtracting(bodyArtRegion)
}

/// Turns saved strokes into an image of the fish's drawing box (cached).
enum StrokeArt {
    private static var cache: [Data: UIImage] = [:]

    static func image(for data: Data) -> UIImage? {
        if let hit = cache[data] { return hit }
        guard let drawing = try? PKDrawing(data: data) else { return nil }
        let size = BubblesFishView.box.size
        var image: UIImage?
        // Render in light mode so PencilKit never inverts the child's colours.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: CGRect(origin: .zero, size: size), scale: 3)
        }
        if cache.count > 20 { cache.removeAll() }
        cache[data] = image
        return image
    }
}

/// The fish silhouette as a SwiftUI shape, sized to the drawing box.
nonisolated struct FishSilhouette: Shape {
    /// Grows the shape outwards (in drawing-box units) so strokes traced
    /// right on the outline aren't cut in half.
    var padding: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let box = BubblesFishView.box
        let transform = CGAffineTransform(scaleX: rect.width / box.width, y: rect.height / box.height)
            .translatedBy(x: -box.minX, y: -box.minY)
        var shape = BubblesFishView.silhouette
        if padding > 0 {
            shape = shape.union(shape.strokedPath(StrokeStyle(lineWidth: padding * 2, lineJoin: .round)))
        }
        return shape.applying(transform)
    }
}

// MARK: - Small fish (Pip and friends)

struct SimpleFishView: View {
    var bodyColor: Color
    var finColor: Color
    var scale: CGFloat = 1
    var facingLeft = false
    var time: Double = 0

    private static let box = CGRect(x: -84, y: -60, width: 140, height: 100)

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -Self.box.minX, y: -Self.box.minY)
            let ink = Theme.ink
            let line = StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)

            var tailContext = context
            tailContext.rotate(by: .degrees(sin(time * 6 + 1) * 9), around: CGPoint(x: -44, y: 0))
            var tail = Path()
            tail.move(to: CGPoint(x: -44, y: 0))
            tail.addLine(to: CGPoint(x: -80, y: -26))
            tail.addQuadCurve(to: CGPoint(x: -80, y: 26), control: CGPoint(x: -72, y: 0))
            tail.closeSubpath()
            tailContext.fill(tail, with: .color(finColor))
            tailContext.stroke(tail, with: .color(ink), style: line)

            var top = Path()
            top.move(to: CGPoint(x: -12, y: -30))
            top.addQuadCurve(to: CGPoint(x: 24, y: -28), control: CGPoint(x: 4, y: -56))
            top.closeSubpath()
            context.fill(top, with: .color(finColor))
            context.stroke(top, with: .color(ink), style: line)

            let fishBody = Path(ellipseIn: CGRect(x: -50, y: -34, width: 100, height: 68))
            context.fill(fishBody, with: .color(bodyColor))
            context.stroke(fishBody, with: .color(ink), style: line)

            let eye = Path(ellipseIn: CGRect(x: 12, y: -18, width: 20, height: 20))
            context.fill(eye, with: .color(.white))
            context.stroke(eye, with: .color(ink), lineWidth: 3)
            context.fill(Path(ellipseIn: CGRect(x: 19, y: -12, width: 10, height: 10)), with: .color(ink))

            var smile = Path()
            smile.move(to: CGPoint(x: 30, y: 10))
            smile.addQuadCurve(to: CGPoint(x: 46, y: 10), control: CGPoint(x: 38, y: 18))
            context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        .frame(width: Self.box.width * scale, height: Self.box.height * scale)
        .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
        .accessibilityHidden(true)
    }
}

private extension GraphicsContext {
    /// Rotates around a point instead of the origin.
    mutating func rotate(by angle: Angle, around point: CGPoint) {
        translateBy(x: point.x, y: point.y)
        rotate(by: angle)
        translateBy(x: -point.x, y: -point.y)
    }
}

import SwiftUI

/// A decoration outline to colour in Aqua Art (and how it looks in the tank).
/// Its base is at (0, 0) and it stands upwards (negative y), like `PlantView`.
struct DecorOutlineView: View {
    var outline: DecorOutline
    var paint: [String: UInt32]
    var scale: CGFloat = 1
    /// A colour spreading out like ink in water (the Fill tool).
    var splash: InkSplash? = nil
    /// Brush lines painted over it (see `OutlineStrokes`).
    var strokes: Data? = nil

    /// Every decoration fits in this box.
    static let box = CGRect(x: -160, y: -360, width: 320, height: 380)

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -Self.box.minX, y: -Self.box.minY)
            for part in outline.parts {
                let shape = DecorShapes.shape(of: part, for: outline)
                let colour = paint[part].map { Color(hex: $0) }
                context.fill(shape, with: .color(colour ?? .white))
                if let splash, splash.part == part {
                    splash.draw(clippedTo: shape, in: &context)
                }
                // Dotted until coloured, like the fish and the plants.
                context.stroke(shape, with: .color(Theme.ink),
                               style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round,
                                                  dash: colour == nil ? [14, 10] : []))
            }
            if strokes != nil {
                var region = Path()
                for part in outline.parts { region.addPath(DecorShapes.shape(of: part, for: outline)) }
                OutlineStrokes.draw(strokes, box: Self.box, clippedTo: region, in: &context)
            }
            context.stroke(DecorShapes.details(for: outline), with: .color(Theme.ink),
                           style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        }
        .frame(width: Self.box.width * scale, height: Self.box.height * scale)
        .accessibilityElement()
        .accessibilityLabel(outline.title)
    }
}

/// A colour spreading from the finger like ink in water, clipped to one part.
struct InkSplash {
    var part: String
    var color: UInt32
    var origin: CGPoint
    var progress: Double

    func draw(clippedTo region: Path, in context: inout GraphicsContext) {
        let p = progress
        let radius = 380 * (1 - pow(1 - p, 3))
        let o = origin
        context.drawLayer { layer in
            layer.clip(to: region)
            var blob = Path()
            for i in 0...56 {
                let a = Double(i) / 56 * 2 * .pi
                let wobble = 1 + 0.07 * sin(a * 5 + p * 14) + 0.04 * sin(a * 9 - p * 9)
                let point = CGPoint(x: o.x + cos(a) * radius * wobble, y: o.y + sin(a) * radius * wobble)
                if i == 0 { blob.move(to: point) } else { blob.addLine(to: point) }
            }
            blob.closeSubpath()
            layer.fill(blob, with: .color(Color(hex: color)))
            layer.stroke(blob, with: .color(.white.opacity(0.45 * (1 - p))), lineWidth: 8)
        }
    }
}

// MARK: - Shapes

enum DecorShapes {
    /// The part at a point (decoration coordinates), top-most first, or nil.
    static func part(at point: CGPoint, for outline: DecorOutline) -> String? {
        outline.parts.reversed().first { shape(of: $0, for: outline).contains(point) }
    }

    static func shape(of part: String, for outline: DecorOutline) -> Path {
        switch (outline, part) {
        // Castle
        case (.castle, "walls"):
            return merge([rect(-100, -150, 200, 150), rect(-130, -210, 60, 210), rect(70, -210, 60, 210), rect(-35, -240, 70, 100)])
        case (.castle, "roofs"):
            return join([triangle((-140, -210), (-100, -290), (-60, -210)),
                         triangle((60, -210), (100, -290), (140, -210)),
                         triangle((-45, -240), (0, -310), (45, -240))])
        case (.castle, "door"):
            return arch(-30, -80, 60, 80)
        case (.castle, "flag"):
            return triangle((-100, -340), (-48, -324), (-100, -308))

        // Treasure chest
        case (.chest, "box"):
            return Path(roundedRect: CGRect(x: -110, y: -110, width: 220, height: 110), cornerRadius: 10)
        case (.chest, "lid"):
            var p = Path()
            p.move(to: CGPoint(x: -110, y: -110))
            p.addLine(to: CGPoint(x: -110, y: -150))
            p.addCurve(to: CGPoint(x: 110, y: -150), control1: CGPoint(x: -100, y: -215), control2: CGPoint(x: 100, y: -215))
            p.addLine(to: CGPoint(x: 110, y: -110))
            p.closeSubpath()
            return p
        case (.chest, "lock"):
            return Path(roundedRect: CGRect(x: -20, y: -132, width: 40, height: 46), cornerRadius: 8)

        // Clam shell
        case (.shell, "shell"):
            var p = Path()
            p.move(to: .zero)
            p.addCurve(to: CGPoint(x: -140, y: -110), control1: CGPoint(x: -60, y: 0), control2: CGPoint(x: -140, y: -40))
            p.addCurve(to: CGPoint(x: 140, y: -110), control1: CGPoint(x: -110, y: -230), control2: CGPoint(x: 110, y: -230))
            p.addCurve(to: .zero, control1: CGPoint(x: 140, y: -40), control2: CGPoint(x: 60, y: 0))
            p.closeSubpath()
            return p
        case (.shell, "pearl"):
            return ellipse(0, -60, 26, 26)

        // Mushroom house
        case (.mushroomHouse, "house"):
            var p = Path()
            p.move(to: CGPoint(x: -70, y: 0))
            p.addCurve(to: CGPoint(x: -60, y: -150), control1: CGPoint(x: -80, y: -60), control2: CGPoint(x: -75, y: -120))
            p.addLine(to: CGPoint(x: 60, y: -150))
            p.addCurve(to: CGPoint(x: 70, y: 0), control1: CGPoint(x: 75, y: -120), control2: CGPoint(x: 80, y: -60))
            p.closeSubpath()
            return p
        case (.mushroomHouse, "cap"):
            var p = Path()
            p.move(to: CGPoint(x: -140, y: -140))
            p.addCurve(to: CGPoint(x: 140, y: -140), control1: CGPoint(x: -140, y: -330), control2: CGPoint(x: 140, y: -330))
            p.addCurve(to: CGPoint(x: -140, y: -140), control1: CGPoint(x: 80, y: -112), control2: CGPoint(x: -80, y: -112))
            p.closeSubpath()
            return p
        case (.mushroomHouse, "door"):
            return arch(-25, -72, 50, 72)
        case (.mushroomHouse, "spots"):
            return join([ellipse(-72, -200, 22, 17), ellipse(0, -250, 26, 19), ellipse(72, -196, 19, 15), ellipse(-14, -178, 13, 10)])

        // Anchor
        case (.anchor, "anchor"):
            var arc = Path()
            arc.move(to: CGPoint(x: -125, y: -115))
            arc.addQuadCurve(to: CGPoint(x: 0, y: -8), control: CGPoint(x: -115, y: -18))
            arc.addQuadCurve(to: CGPoint(x: 125, y: -115), control: CGPoint(x: 115, y: -18))
            arc.addLine(to: CGPoint(x: 98, y: -105))
            arc.addQuadCurve(to: CGPoint(x: 0, y: -40), control: CGPoint(x: 90, y: -46))
            arc.addQuadCurve(to: CGPoint(x: -98, y: -105), control: CGPoint(x: -90, y: -46))
            arc.closeSubpath()
            return merge([rect(-14, -262, 28, 236), Path(roundedRect: CGRect(x: -72, y: -236, width: 144, height: 24), cornerRadius: 12), arc])
        case (.anchor, "ring"):
            return ellipse(0, -292, 34, 34).subtracting(ellipse(0, -292, 17, 17))

        // Starfish
        case (.starfish, "star"):
            var p = Path()
            for i in 0..<10 {
                let a = (Double(i) * 36 - 90) * .pi / 180
                let r: CGFloat = i % 2 == 0 ? 125 : 56
                let point = CGPoint(x: cos(a) * r, y: -118 + sin(a) * r)
                if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
            }
            p.closeSubpath()
            return p
        case (.starfish, "spots"):
            var spots = [ellipse(0, -118, 15, 15)]
            for i in 0..<5 {
                let a = (Double(i) * 72 - 90) * .pi / 180
                spots.append(ellipse(cos(a) * 78, -118 + sin(a) * 78, 10, 10))
            }
            return join(spots)

        default:
            return Path()
        }
    }

    /// Lines drawn on top (windows, bands, ridges, the flag pole).
    static func details(for outline: DecorOutline) -> Path {
        var p = Path()
        switch outline {
        case .castle:
            p.addPath(arch(-112, -170, 24, 36))
            p.addPath(arch(88, -170, 24, 36))
            p.addPath(arch(-12, -205, 24, 34))
            p.move(to: CGPoint(x: -100, y: -290))
            p.addLine(to: CGPoint(x: -100, y: -342))
        case .chest:
            for x: CGFloat in [-70, 70] {
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x, y: -110))
                p.move(to: CGPoint(x: x, y: -110))
                p.addLine(to: CGPoint(x: x, y: -178))
            }
        case .shell:
            let ridges: [((CGFloat, CGFloat), (CGFloat, CGFloat))] = [
                ((-35, -85), (-112, -128)), ((-18, -100), (-60, -172)), ((0, -104), (0, -186)),
                ((18, -100), (60, -172)), ((35, -85), (112, -128)),
            ]
            for (from, to) in ridges {
                p.move(to: CGPoint(x: from.0, y: from.1))
                p.addLine(to: CGPoint(x: to.0, y: to.1))
            }
        case .mushroomHouse:
            p.addEllipse(in: CGRect(x: 26, y: -116, width: 28, height: 28))
        case .anchor, .starfish:
            break
        }
        return p
    }

    // MARK: Helpers

    private static func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
        Path(CGRect(x: x, y: y, width: w, height: h))
    }

    /// A rectangle with a round top (doors and windows).
    private static func arch(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: w / 2, topTrailingRadius: w / 2)
            .path(in: CGRect(x: x, y: y, width: w, height: h))
    }

    private static func triangle(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ c: (CGFloat, CGFloat)) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: a.0, y: a.1))
        p.addLine(to: CGPoint(x: b.0, y: b.1))
        p.addLine(to: CGPoint(x: c.0, y: c.1))
        p.closeSubpath()
        return p
    }

    private static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }

    /// One outline round several overlapping shapes (no lines inside).
    private static func merge(_ paths: [Path]) -> Path {
        paths.dropFirst().reduce(paths.first ?? Path()) { $0.union($1) }
    }

    private static func join(_ paths: [Path]) -> Path {
        var p = Path()
        for path in paths { p.addPath(path) }
        return p
    }
}

//
//  PlantView.swift
//  AquaKind
//
//  Created by Piyush Pareek on 04/11/26.
//

import SwiftUI

/// A plant drawn from the prototype's SVG ("Make a plant"). The plant's base
/// is at (0, 0) and it grows upwards (negative y).
struct PlantView: View {
    var kind: PlantKind
    var paint: PlantPaint
    var scale: CGFloat = 1
    /// Sways gently around its base. Pass a time value; 0 keeps it still.
    var time: Double = 0
    /// A colour spreading out like ink in water (Aqua Art's Fill tool).
    var splash: Splash? = nil

    struct Splash {
        var part: PlantPart
        var color: UInt32
        var origin: CGPoint
        var progress: Double
    }

    /// Every plant fits in this box (x -175…175, y -510…50).
    static let box = CGRect(x: -175, y: -510, width: 350, height: 560)

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -Self.box.minX, y: -Self.box.minY)
            // Sway around the base, like a plant in moving water.
            context.rotate(by: .degrees(sin(time * 2 * .pi / 4.5) * 3))
            draw(in: &context)
        }
        .frame(width: Self.box.width * scale, height: Self.box.height * scale)
        .accessibilityElement()
        .accessibilityLabel(kind.title)
    }

    private func draw(in context: inout GraphicsContext) {
        for stem in PlantShapes.stems(for: kind) {
            context.stroke(stem, with: .color(Theme.leafDark), style: StrokeStyle(lineWidth: 12, lineCap: .round))
        }
        for part in [PlantPart.leaves, .tips] {
            let shape = PlantShapes.shape(of: part, for: kind)
            context.fill(shape, with: .color(paint.color(for: part) ?? .white))
            if let splash, splash.part == part {
                drawSplash(splash, clippedTo: shape, in: &context)
            }
            // Dotted until coloured, like the fish.
            let solid = paint.color(for: part) != nil
            context.stroke(shape, with: .color(Theme.ink),
                           style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round, dash: solid ? [] : [14, 10]))
        }
        // The child's brush lines, inside the leaves (they sway with them).
        if paint.strokes != nil {
            var region = PlantShapes.shape(of: .leaves, for: kind)
            region.addPath(PlantShapes.shape(of: .tips, for: kind))
            OutlineStrokes.draw(paint.strokes, box: Self.box, clippedTo: region, in: &context)
        }
    }

    private func drawSplash(_ splash: Splash, clippedTo region: Path, in context: inout GraphicsContext) {
        let p = splash.progress
        let radius = 360 * (1 - pow(1 - p, 3))
        let color = Color(hex: splash.color)
        let o = splash.origin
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
            layer.fill(blob, with: .color(color))
            layer.stroke(blob, with: .color(.white.opacity(0.45 * (1 - p))), lineWidth: 8)
        }
    }
}

// MARK: - Shapes (straight from the prototype SVG)

enum PlantShapes {
    static func stems(for kind: PlantKind) -> [Path] {
        switch kind {
        case .tallWeed:
            return [
                curve(from: .zero, to: CGPoint(x: -4, y: -440), CGPoint(x: -10, y: -120), CGPoint(x: 14, y: -220)),
                curve(from: .zero, to: CGPoint(x: -110, y: -270), CGPoint(x: -30, y: -100), CGPoint(x: -80, y: -150)),
                curve(from: .zero, to: CGPoint(x: 110, y: -280), CGPoint(x: 34, y: -96), CGPoint(x: 84, y: -150)),
            ]
        case .lotus:
            return [curve(from: CGPoint(x: 0, y: -20), to: CGPoint(x: 0, y: -330), CGPoint(x: -10, y: -120), CGPoint(x: 12, y: -240))]
        case .grassTuft, .fernBush, .anemone:
            return []
        case .kelp:
            return [
                curve(from: CGPoint(x: -20, y: 0), to: CGPoint(x: -40, y: -470), CGPoint(x: -80, y: -150), CGPoint(x: 30, y: -320)),
                curve(from: CGPoint(x: 30, y: 0), to: CGPoint(x: 60, y: -400), CGPoint(x: 90, y: -120), CGPoint(x: 0, y: -260)),
            ]
        case .coralFan:
            return [curve(from: .zero, to: CGPoint(x: 0, y: -90), CGPoint(x: -8, y: -30), CGPoint(x: 8, y: -60))]
        case .bambooReed:
            return [
                curve(from: CGPoint(x: -50, y: 0), to: CGPoint(x: -60, y: -420), CGPoint(x: -46, y: -150), CGPoint(x: -64, y: -300)),
                curve(from: CGPoint(x: 10, y: 0), to: CGPoint(x: 15, y: -460), CGPoint(x: 18, y: -160), CGPoint(x: 8, y: -320)),
                curve(from: CGPoint(x: 70, y: 0), to: CGPoint(x: 85, y: -380), CGPoint(x: 72, y: -130), CGPoint(x: 90, y: -260)),
            ]
        }
    }

    static func shape(of part: PlantPart, for kind: PlantKind) -> Path {
        switch (kind, part) {
        case (.tallWeed, .tips):
            return join([ellipse(-4, -430, 34, 62), ellipse(-110, -262, 30, 56, -18), ellipse(110, -272, 30, 56, 18)])
        case (.tallWeed, .leaves):
            return join([ellipse(-36, -150, 26, 50, -24), ellipse(36, -110, 26, 46, 24), ellipse(-14, -300, 24, 46, -14)])
        case (.lotus, .leaves):
            return ellipse(0, -20, 150, 34)
        case (.lotus, .tips):
            var p = Path()
            p.move(to: CGPoint(x: 0, y: -470))
            p.addCurve(to: CGPoint(x: 0, y: -330), control1: CGPoint(x: -60, y: -420), control2: CGPoint(x: -60, y: -360))
            p.addCurve(to: CGPoint(x: 0, y: -470), control1: CGPoint(x: 60, y: -360), control2: CGPoint(x: 60, y: -420))
            p.closeSubpath()
            p.move(to: CGPoint(x: 0, y: -330))
            p.addCurve(to: CGPoint(x: -150, y: -420), control1: CGPoint(x: -90, y: -340), control2: CGPoint(x: -140, y: -380))
            p.addCurve(to: CGPoint(x: 0, y: -330), control1: CGPoint(x: -90, y: -420), control2: CGPoint(x: -30, y: -390))
            p.closeSubpath()
            p.move(to: CGPoint(x: 0, y: -330))
            p.addCurve(to: CGPoint(x: 150, y: -420), control1: CGPoint(x: 90, y: -340), control2: CGPoint(x: 140, y: -380))
            p.addCurve(to: CGPoint(x: 0, y: -330), control1: CGPoint(x: 90, y: -420), control2: CGPoint(x: 30, y: -390))
            p.closeSubpath()
            return p
        case (.grassTuft, .leaves):
            var p = Path()
            p.move(to: CGPoint(x: -120, y: 0))
            p.addCurve(to: CGPoint(x: -60, y: -230), control1: CGPoint(x: -110, y: -120), control2: CGPoint(x: -80, y: -180))
            p.addCurve(to: CGPoint(x: -80, y: 0), control1: CGPoint(x: -60, y: -160), control2: CGPoint(x: -70, y: -80))
            p.closeSubpath()
            p.move(to: CGPoint(x: -40, y: 0))
            p.addCurve(to: CGPoint(x: 0, y: -280), control1: CGPoint(x: -40, y: -140), control2: CGPoint(x: -20, y: -220))
            p.addCurve(to: CGPoint(x: 0, y: 0), control1: CGPoint(x: 6, y: -200), control2: CGPoint(x: 0, y: -100))
            p.closeSubpath()
            p.move(to: CGPoint(x: 40, y: 0))
            p.addCurve(to: CGPoint(x: 100, y: -240), control1: CGPoint(x: 40, y: -120), control2: CGPoint(x: 70, y: -190))
            p.addCurve(to: CGPoint(x: 80, y: 0), control1: CGPoint(x: 90, y: -160), control2: CGPoint(x: 80, y: -80))
            p.closeSubpath()
            return p
        case (.grassTuft, .tips):
            return join([ellipse(-60, -236, 22, 22), ellipse(100, -246, 22, 22)])

        case (.kelp, .leaves):
            return join([leaf(-52, -120, length: 110, width: 34, degrees: -55), leaf(-12, -230, length: 120, width: 34, degrees: 48),
                         leaf(-44, -350, length: 100, width: 30, degrees: -48), leaf(66, -110, length: 100, width: 30, degrees: 52),
                         leaf(44, -250, length: 100, width: 30, degrees: -42), leaf(40, -340, length: 86, width: 26, degrees: 46)])
        case (.kelp, .tips):
            return join([ellipse(-40, -480, 18, 22), ellipse(60, -410, 18, 22), ellipse(-8, -300, 12, 14)])

        case (.coralFan, .leaves):
            var p = Path()
            p.move(to: CGPoint(x: 0, y: -80))
            p.addCurve(to: CGPoint(x: -160, y: -300), control1: CGPoint(x: -80, y: -100), control2: CGPoint(x: -160, y: -190))
            p.addCurve(to: CGPoint(x: 160, y: -300), control1: CGPoint(x: -120, y: -430), control2: CGPoint(x: 120, y: -430))
            p.addCurve(to: CGPoint(x: 0, y: -80), control1: CGPoint(x: 160, y: -190), control2: CGPoint(x: 80, y: -100))
            p.closeSubpath()
            return p
        case (.coralFan, .tips):
            return join([ellipse(-150, -306, 16, 16), ellipse(-96, -372, 16, 16), ellipse(-32, -398, 16, 16),
                         ellipse(32, -398, 16, 16), ellipse(96, -372, 16, 16), ellipse(150, -306, 16, 16)])

        case (.bambooReed, .leaves):
            return join([leaf(-20, 0, length: 260, width: 30, degrees: -26), leaf(30, 0, length: 300, width: 28, degrees: 16),
                         leaf(0, 0, length: 190, width: 26, degrees: -54), leaf(44, 0, length: 210, width: 26, degrees: 50)])
        case (.bambooReed, .tips):
            return join([ellipse(-60, -420, 17, 52, -2), ellipse(15, -462, 17, 56, 1), ellipse(85, -380, 17, 48, 4)])

        case (.fernBush, .leaves):
            return join(Self.fernFronds.map { leaf(0, 0, length: $0.length, width: 52, degrees: $0.degrees) })
        case (.fernBush, .tips):
            return join(Self.fernFronds.enumerated().filter { $0.offset % 2 == 1 }.map { _, frond in
                let a = frond.degrees * .pi / 180
                return ellipse(sin(a) * frond.length * 0.8, -cos(a) * frond.length * 0.8, 15, 15)
            })

        case (.anemone, .leaves):
            var p = Path()
            p.move(to: CGPoint(x: -70, y: 0))
            p.addCurve(to: CGPoint(x: -84, y: -150), control1: CGPoint(x: -90, y: -50), control2: CGPoint(x: -104, y: -110))
            p.addLine(to: CGPoint(x: 84, y: -150))
            p.addCurve(to: CGPoint(x: 70, y: 0), control1: CGPoint(x: 104, y: -110), control2: CGPoint(x: 90, y: -50))
            p.closeSubpath()
            p.addPath(ellipse(0, -150, 86, 26))
            return p
        case (.anemone, .tips):
            return join((0..<7).map { i in
                let degrees = -66 + CGFloat(i) * 22
                let a = degrees * .pi / 180
                return ellipse(sin(a) * 74, -170 - cos(a) * 64, 14, 52, degrees)
            })
        }
    }

    /// The fern's fronds, fanned out from its base.
    private static let fernFronds: [(degrees: CGFloat, length: CGFloat)] = [
        (-72, 200), (-48, 260), (-24, 300), (0, 320), (24, 300), (48, 260), (72, 200),
    ]

    /// A pointed leaf growing from (bx, by), pointing at `degrees` (0 = up, positive = right).
    private static func leaf(_ bx: CGFloat, _ by: CGFloat, length: CGFloat, width: CGFloat, degrees: CGFloat) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: 0, y: -length), control: CGPoint(x: -width, y: -length * 0.45))
        p.addQuadCurve(to: .zero, control: CGPoint(x: width, y: -length * 0.55))
        p.closeSubpath()
        return p.applying(CGAffineTransform(rotationAngle: degrees * .pi / 180)
            .concatenating(CGAffineTransform(translationX: bx, y: by)))
    }

    /// Which part of the plant is at a point (plant coordinates), or nil.
    static func part(at point: CGPoint, for kind: PlantKind) -> PlantPart? {
        if shape(of: .tips, for: kind).contains(point) { return .tips }
        if shape(of: .leaves, for: kind).contains(point) { return .leaves }
        return nil
    }

    private static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ degrees: CGFloat = 0) -> Path {
        Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
            .applying(CGAffineTransform(rotationAngle: degrees * .pi / 180)
                .concatenating(CGAffineTransform(translationX: cx, y: cy)))
    }

    private static func curve(from a: CGPoint, to b: CGPoint, _ c1: CGPoint, _ c2: CGPoint) -> Path {
        var p = Path()
        p.move(to: a)
        p.addCurve(to: b, control1: c1, control2: c2)
        return p
    }

    private static func join(_ paths: [Path]) -> Path {
        var p = Path()
        for path in paths { p.addPath(path) }
        return p
    }
}

// MARK: - The child's plants in the home tank

struct PlantsLayer: View {
    let plants: [Plant]
    let size: CGSize
    let time: Double
    /// A plant that was just planted: a seed falls in, then it sprouts.
    var growing: PlantKind? = nil
    var growStart: Date = .distantPast
    var now: Date = .now
    /// The thing being carried by the child's finger (it lifts and follows).
    var moving: TankItemID? = nil
    var moveOffset: CGSize = .zero
    var moveScale: CGFloat = 1

    /// Where a plant really is: moved by hand, or its usual spot.
    static func placement(of plant: Plant) -> (x: CGFloat, y: CGFloat, scale: CGFloat) {
        let spot = spot(for: plant.kind)
        guard let place = plant.place else { return (spot.x, spot.y, spot.scale) }
        return (CGFloat(place.x), CGFloat(place.y), spot.scale * CGFloat(place.scale))
    }

    /// Where each plant grows (its base, in the prototype's 1194 × 834 tank),
    /// how big it is there, and a sway offset so they don't move in step.
    static func spot(for kind: PlantKind) -> (x: CGFloat, y: CGFloat, scale: CGFloat, sway: Double) {
        switch kind {
        case .tallWeed: (262, 676, 0.40, 0)
        case .lotus: (560, 694, 0.34, 1.3)
        case .grassTuft: (930, 772, 0.36, 2.1)
        case .kelp: (120, 690, 0.42, 0.7)
        case .coralFan: (1110, 700, 0.30, 1.9)
        case .bambooReed: (730, 688, 0.36, 2.6)
        case .fernBush: (410, 762, 0.30, 3.3)
        case .anemone: (870, 806, 0.22, 0.4)
        }
    }

    var body: some View {
        ZStack {
            ForEach(plants) { plant in
                let spot = Self.spot(for: plant.kind)
                let placed = Self.placement(of: plant)
                let s = size.designScale * placed.scale
                let base = size.fromDesign(placed.x, placed.y)
                let age = plant.kind == growing ? now.timeIntervalSince(growStart) : 99
                let lifted = moving == .plant(plant.id)

                PlantView(kind: plant.kind, paint: plant.paint, scale: s, time: time + spot.sway)
                    // Grows up from its base, not from its middle.
                    .scaleEffect(Self.sprout(age) * (lifted ? moveScale : 1),
                                 anchor: UnitPoint(x: 0.5, y: -PlantView.box.minY / PlantView.box.height))
                    .shadow(color: .black.opacity(lifted ? 0.35 : 0), radius: 12, y: 14)
                    .position(x: base.x + PlantView.box.midX * s, y: base.y + PlantView.box.midY * s)
                    .offset(lifted ? moveOffset : .zero)

                if age < 0.8 {
                    // The seed sinking through the water to its spot.
                    let fall = max(0, min(1, age / 0.7))
                    Capsule()
                        .fill(Color(hex: 0xA0673A))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                        .frame(width: 14 * size.designScale, height: 20 * size.designScale)
                        .rotationEffect(.degrees(fall * 200))
                        .position(x: base.x + sin(fall * 6) * 12,
                                  y: base.y - 420 * size.designScale * (1 - fall * fall))
                        .opacity(age < 0 ? 0 : 1)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 0 while the seed falls, then a springy sprout that overshoots a little and settles.
    static func sprout(_ age: Double) -> CGFloat {
        guard age < 1.6 else { return 1 }
        let q = (age - 0.7) / 0.9
        guard q > 0 else { return 0 }
        let x = min(1, q) - 1
        let s = 1.7
        return CGFloat(1 + (s + 1) * x * x * x + s * x * x)
    }
}

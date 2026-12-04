import SwiftUI

/// The aquarium behind every screen, drawn from the home-screen SVG.
/// It is drawn in the prototype's 1194 × 834 space and stretched to fit
/// any iPad, so all the numbers below match the HTML.
struct TankBackdrop: View {
    enum Style {
        /// Water and sand only (name screen, build screens).
        case plain
        /// The full tank: plants, rocks, coral, shell, starfish.
        case decorated
    }

    var style: Style = .decorated
    /// Seconds, used for swaying plants and rising bubbles.
    var time: Double = 0
    /// The sand the child picked when building the tank.
    var sand: Color = Theme.sand
    /// Sand hills the child shaped when building the tank (nil = the usual sand).
    var sandShape: [Double]? = nil
    /// Draw the back glass and the side walls in perspective, so it feels
    /// like standing in front of a real aquarium (the home tank).
    var aquariumWalls = false
    /// How far back the sand floor goes (`TankLook.depthScale`, 1 = as built):
    /// a bigger, wider tank shows more floor stretching away behind the front sand.
    var floorDepth: CGFloat = 1

    var body: some View {
        // Tiled: a long aquarium (the bigger sizes) is wider than one Canvas
        // may be, and the water used to stop halfway.
        TiledCanvas { context, size in
            let design = Theme.designSize
            context.scaleBy(x: size.width / design.width, y: size.height / design.height)
            drawWater(&context)
            drawRays(&context)
            if aquariumWalls { drawWalls(&context) }
            drawAmbientBubbles(&context)
            if style == .decorated { drawPlants(&context) }
            drawSand(&context)
            if style == .decorated { drawDecor(&context) }
        }
        .accessibilityHidden(true)
    }

    // MARK: Layers

    private func drawWater(_ context: inout GraphicsContext) {
        let full = CGRect(origin: .zero, size: Theme.designSize)
        context.fill(Path(full), with: .color(Theme.waterTop))

        var mid = Path()
        mid.move(to: CGPoint(x: 0, y: 250))
        mid.addCurve(to: CGPoint(x: 600, y: 250), control1: CGPoint(x: 200, y: 225), control2: CGPoint(x: 400, y: 275))
        mid.addCurve(to: CGPoint(x: 1194, y: 255), control1: CGPoint(x: 800, y: 225), control2: CGPoint(x: 1000, y: 225))
        mid.addLine(to: CGPoint(x: 1194, y: 834))
        mid.addLine(to: CGPoint(x: 0, y: 834))
        mid.closeSubpath()
        context.fill(mid, with: .color(Theme.waterMid))

        var deep = Path()
        deep.move(to: CGPoint(x: 0, y: 470))
        deep.addCurve(to: CGPoint(x: 640, y: 468), control1: CGPoint(x: 220, y: 445), control2: CGPoint(x: 420, y: 495))
        deep.addCurve(to: CGPoint(x: 1194, y: 475), control1: CGPoint(x: 860, y: 441), control2: CGPoint(x: 1010, y: 445))
        deep.addLine(to: CGPoint(x: 1194, y: 834))
        deep.addLine(to: CGPoint(x: 0, y: 834))
        deep.closeSubpath()
        context.fill(deep, with: .color(Theme.waterDeep))
    }

    private func drawRays(_ context: inout GraphicsContext) {
        let rays: [([CGPoint], Double)] = [
            ([.init(x: 180, y: 0), .init(x: 300, y: 0), .init(x: 520, y: 640), .init(x: 380, y: 640)], 0.10),
            ([.init(x: 560, y: 0), .init(x: 640, y: 0), .init(x: 760, y: 600), .init(x: 660, y: 600)], 0.08),
            ([.init(x: 860, y: 0), .init(x: 960, y: 0), .init(x: 1060, y: 620), .init(x: 940, y: 620)], 0.08),
        ]
        for (points, opacity) in rays {
            var p = Path()
            p.addLines(points)
            p.closeSubpath()
            context.fill(p, with: .color(.white.opacity(opacity)))
        }
    }

    private func drawAmbientBubbles(_ context: inout GraphicsContext) {
        // (x, start y, radius, delay) from the SVG; each rises over 7 s and loops.
        let bubbles: [(CGFloat, CGFloat, CGFloat, Double)] = [
            (262, 640, 8, 0), (420, 620, 5, 2.2), (690, 610, 7, 1.1),
            (945, 650, 10, 4.4), (1080, 600, 6, 5.3), (130, 580, 6, 2.9),
        ]
        for (x, y, r, delay) in bubbles {
            let progress = ((time + delay).truncatingRemainder(dividingBy: 7)) / 7
            let opacity = progress < 0.1 ? progress * 9 : 0.9 * (1 - progress)
            let cy = y - 560 * progress
            let circle = Path(ellipseIn: CGRect(x: x - r, y: cy - r, width: r * 2, height: r * 2))
            context.stroke(circle, with: .color(.white.opacity(opacity * 0.85)), lineWidth: 3)
        }
    }

    private func drawPlants(_ context: inout GraphicsContext) {
        let line = StrokeStyle(lineWidth: 3.5)
        // Two kelp plants that sway gently around their base.
        let plants: [(base: CGPoint, stem: [CGPoint], leaves: [(CGPoint, CGFloat, CGFloat, Double)], delay: Double)] = [
            (CGPoint(x: 175, y: 674),
             [CGPoint(x: 175, y: 674), CGPoint(x: 165, y: 600), CGPoint(x: 190, y: 540), CGPoint(x: 172, y: 440)],
             [(CGPoint(x: 153, y: 612), 28, 12, -25), (CGPoint(x: 197, y: 562), 28, 12, 25),
              (CGPoint(x: 156, y: 502), 26, 11, -25), (CGPoint(x: 190, y: 456), 24, 11, 30)], 0),
            (CGPoint(x: 990, y: 674),
             [CGPoint(x: 990, y: 674), CGPoint(x: 1000, y: 600), CGPoint(x: 975, y: 540), CGPoint(x: 995, y: 450)],
             [(CGPoint(x: 968, y: 615), 28, 12, -30), (CGPoint(x: 1013, y: 565), 28, 12, 25),
              (CGPoint(x: 974, y: 505), 25, 11, -25), (CGPoint(x: 1012, y: 463), 23, 10, 30)], 0.6),
        ]
        for plant in plants {
            var c = context
            let sway = Angle.degrees(sin((time + plant.delay) * 2 * .pi / 4.5) * 4)
            c.translateBy(x: plant.base.x, y: plant.base.y)
            c.rotate(by: sway)
            c.translateBy(x: -plant.base.x, y: -plant.base.y)

            var stem = Path()
            stem.move(to: plant.stem[0])
            stem.addCurve(to: plant.stem[3], control1: plant.stem[1], control2: plant.stem[2])
            c.stroke(stem, with: .color(Theme.leafDark), style: StrokeStyle(lineWidth: 7, lineCap: .round))

            for (center, rx, ry, degrees) in plant.leaves {
                var leaf = c
                leaf.translateBy(x: center.x, y: center.y)
                leaf.rotate(by: .degrees(degrees))
                let ellipse = Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
                leaf.fill(ellipse, with: .color(Theme.leaf))
                leaf.stroke(ellipse, with: .color(Theme.ink), style: line)
            }
        }
    }

    /// The back glass (a bit darker and further away) and the two side walls
    /// running towards you, like looking into a real tank from the front.
    private func drawWalls(_ context: inout GraphicsContext) {
        let inset: CGFloat = 70, backFloor: CGFloat = 612
        // Side walls: darker panels narrowing towards the back.
        for left in [true, false] {
            var wall = Path()
            let x0: CGFloat = left ? 0 : 1194, x1: CGFloat = left ? inset : 1194 - inset
            wall.move(to: CGPoint(x: x0, y: 0))
            wall.addLine(to: CGPoint(x: x1, y: 0))
            wall.addLine(to: CGPoint(x: x1, y: backFloor))
            wall.addLine(to: CGPoint(x: x0, y: 700))
            wall.closeSubpath()
            context.fill(wall, with: .linearGradient(Gradient(colors: [.black.opacity(0.14), .black.opacity(0.05)]),
                                                     startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x1, y: 0)))
        }
        // The back glass corners and floor edge.
        var edges = Path()
        edges.move(to: CGPoint(x: inset, y: 0)); edges.addLine(to: CGPoint(x: inset, y: backFloor))
        edges.move(to: CGPoint(x: 1194 - inset, y: 0)); edges.addLine(to: CGPoint(x: 1194 - inset, y: backFloor))
        edges.move(to: CGPoint(x: inset, y: backFloor)); edges.addLine(to: CGPoint(x: 0, y: 700))
        edges.move(to: CGPoint(x: 1194 - inset, y: backFloor)); edges.addLine(to: CGPoint(x: 1194, y: 700))
        context.stroke(edges, with: .color(.white.opacity(0.35)), lineWidth: 3)
        // The water near the back glass is a little deeper blue.
        context.fill(Path(CGRect(x: inset, y: 0, width: 1194 - inset * 2, height: backFloor)),
                     with: .linearGradient(Gradient(colors: [.clear, Theme.waterDeep.opacity(0.25)]),
                                           startPoint: CGPoint(x: 0, y: 200), endPoint: CGPoint(x: 0, y: backFloor)))
    }

    private func drawSand(_ context: inout GraphicsContext) {
        var sand = Path()
        if let sandShape, sandShape.count >= 2 {
            // The child's own hills, through the same smooth curve as when they made them.
            let n = sandShape.count
            let pts = (0..<n).map { i in
                CGPoint(x: 1194 * CGFloat(i) / CGFloat(n - 1), y: 668 - CGFloat(sandShape[i]) * 300)
            }
            sand.move(to: pts[0])
            for i in 1..<n {
                sand.addQuadCurve(to: CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2),
                                  control: pts[i - 1])
            }
            sand.addLine(to: pts[n - 1])
        } else {
            sand.move(to: CGPoint(x: 0, y: 662))
            sand.addCurve(to: CGPoint(x: 520, y: 664), control1: CGPoint(x: 160, y: 632), control2: CGPoint(x: 330, y: 692))
            sand.addCurve(to: CGPoint(x: 1194, y: 670), control1: CGPoint(x: 710, y: 636), control2: CGPoint(x: 900, y: 632))
        }
        sand.addLine(to: CGPoint(x: 1194, y: 834))
        sand.addLine(to: CGPoint(x: 0, y: 834))
        sand.closeSubpath()

        // Depth, so a flat screen feels like a real 3D tank:
        // 1. a soft shadow where the sand meets the water;
        var shadow = context
        shadow.addFilter(.blur(radius: 14))
        shadow.stroke(sand.applying(CGAffineTransform(translationX: 0, y: -8)), with: .color(.black.opacity(0.16)), lineWidth: 22)
        // 2. the floor going away to the back of the tank: paler and hazier;
        // (Deeper in a bigger tank: up to about 80 points of floor instead of 30.
        // Only the far floor rises, so nothing standing on the front sand moves.)
        let backRise = 30 + 100 * max(0, floorDepth - 1)
        let back = sand.applying(CGAffineTransform(translationX: 0, y: -backRise))
        context.fill(back, with: .color(self.sand.mix(with: Theme.waterDeep, by: 0.45)))
        // 3. the front sand lit from above: bright on top, darker towards you.
        context.fill(sand, with: .linearGradient(
            Gradient(stops: [
                .init(color: self.sand.mix(with: .white, by: 0.35), location: 0),
                .init(color: self.sand, location: 0.35),
                .init(color: self.sand.mix(with: .black, by: 0.22), location: 1),
            ]),
            startPoint: CGPoint(x: 0, y: 630), endPoint: CGPoint(x: 0, y: 834)))
        // 4. ripples in the sand, closer together further back (perspective),
        //    each with a light crest and a shadowed trough;
        var floor = context
        floor.clip(to: sand)
        let rows: [CGFloat] = [688, 702, 720, 744, 774, 812]
        for (k, y) in rows.enumerated() {
            let near = CGFloat(k + 1) / CGFloat(rows.count)
            var ripple = Path()
            var x: CGFloat = -20
            ripple.move(to: CGPoint(x: x, y: y))
            while x <= 1214 {
                x += 14
                ripple.addLine(to: CGPoint(x: x, y: y + sin(x / (60 + 40 * near) + CGFloat(k)) * (2 + 5 * near)))
            }
            floor.stroke(ripple.applying(CGAffineTransform(translationX: 0, y: -2)),
                         with: .color(.white.opacity(0.28)), lineWidth: 1 + 2 * near)
            floor.stroke(ripple.applying(CGAffineTransform(translationX: 0, y: 2)),
                         with: .color(self.sand.mix(with: .black, by: 0.35).opacity(0.35)), lineWidth: 1 + 2.5 * near)
        }
        // 5. a pool of light on the middle of the floor.
        floor.fill(Path(ellipseIn: CGRect(x: 297, y: 640, width: 600, height: 170)),
                   with: .radialGradient(Gradient(colors: [.white.opacity(0.22), .clear]),
                                         center: CGPoint(x: 597, y: 700), startRadius: 0, endRadius: 320))
        context.stroke(sand, with: .color(Theme.ink), lineWidth: Theme.outline)

        let grains: [(CGFloat, CGFloat, CGFloat)] = [
            (80, 720, 4), (150, 770, 3), (260, 745, 4), (430, 780, 3), (560, 712, 4), (690, 790, 3),
            (780, 740, 4), (960, 785, 3), (1050, 730, 4), (1140, 770, 3), (350, 800, 4), (880, 805, 3),
        ]
        for (x, y, r) in grains {
            context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.black.opacity(0.08)))
        }
    }

    private func drawDecor(_ context: inout GraphicsContext) {
        let ink = GraphicsContext.Shading.color(Theme.ink)
        func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
        }
        // Rocks
        for (rock, color) in [(ellipse(320, 694, 62, 34), Theme.rock), (ellipse(372, 706, 40, 24), Theme.rockLight),
                              (ellipse(850, 700, 70, 40), Theme.rock), (ellipse(905, 716, 30, 18), Theme.rockLight)] {
            context.fill(rock, with: .color(color))
            context.stroke(rock, with: ink, lineWidth: Theme.outline)
        }
        // Coral
        var coral = Path()
        coral.move(to: CGPoint(x: 700, y: 704))
        coral.addCurve(to: CGPoint(x: 680, y: 640), control1: CGPoint(x: 700, y: 672), control2: CGPoint(x: 690, y: 656))
        coral.move(to: CGPoint(x: 700, y: 682))
        coral.addCurve(to: CGPoint(x: 730, y: 642), control1: CGPoint(x: 712, y: 668), control2: CGPoint(x: 722, y: 656))
        coral.move(to: CGPoint(x: 700, y: 668))
        coral.addCurve(to: CGPoint(x: 702, y: 626), control1: CGPoint(x: 700, y: 652), control2: CGPoint(x: 704, y: 642))
        context.stroke(coral, with: .color(Theme.coralPlant), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        // Shell
        var shell = Path()
        shell.move(to: CGPoint(x: 478, y: 738))
        shell.addQuadCurve(to: CGPoint(x: 522, y: 738), control: CGPoint(x: 500, y: 690))
        shell.closeSubpath()
        context.fill(shell, with: .color(Theme.shell))
        context.stroke(shell, with: ink, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
        // Starfish
        let star: [CGPoint] = [(610, 721), (617, 738), (634, 739), (621, 750), (626, 767), (610, 757),
                               (594, 767), (599, 750), (586, 739), (603, 738)].map { CGPoint(x: $0.0, y: $0.1) }
        var starPath = Path()
        starPath.addLines(star)
        starPath.closeSubpath()
        context.fill(starPath, with: .color(Theme.starfish))
        context.stroke(starPath, with: ink, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
    }
}

/// Converts a point from the prototype's 1194 × 834 space to the real screen.
extension CGSize {
    func fromDesign(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * width / Theme.designSize.width, y: y * height / Theme.designSize.height)
    }

    /// Uniform scale so drawings keep their shape on every iPad.
    var designScale: CGFloat {
        min(width / Theme.designSize.width, height / Theme.designSize.height)
    }
}

import SwiftUI

/// The Christmas story, drawn and animated in code (docs/Theme_Christmas.md §5),
/// instead of emoji in a row:
/// 1. Night, snow falls on a little town, windows light up one by one.
/// 2. A big bright star rises and shines over the town.
/// 3. **Touch:** "Tap the star!" The paper star lantern lights up, then the
///    tree's lights come on one by one, and gifts and cake appear.
/// 4. A gift floats from one window to another; every window glows.
/// 5. The camera sinks under the sea: dark, empty water, one star twinkling
///    through the surface (a blank page in disguise).
/// No characters and no holy figures are drawn (content rule 4.7).
struct ChristmasStoryScene: View {
    let index: Int
    /// Seconds since this scene began.
    let age: Double
    /// The clock (0 with Reduce Motion: everything holds still).
    let t: Double
    /// Scene 3: has the child tapped the star yet?
    let starLit: Bool
    /// When the star was tapped (for the lights coming on one by one).
    let litAge: Double
    var onTapStar: () -> Void

    var body: some View {
        GeometryReader { geo in
            let screen = geo.size
            ZStack {
                Canvas { ctx, size in
                    switch index {
                    case 0, 1: drawTown(&ctx, size, allLit: index == 1)
                    case 2: drawLanternScene(&ctx, size)
                    case 3: drawGiving(&ctx, size)
                    default: drawUnderSea(&ctx, size)
                    }
                }
                if index == 2 { starButton(screen) }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: Pieces shared by the scenes

    private static let night = Gradient(colors: [Color(hex: 0x0B1B3A), Color(hex: 0x1F2F63), Color(hex: 0x33407A)])
    private static let windowOn = Color(hex: 0xFFD27A)
    private static let windowOff = Color(hex: 0x24324F)

    private func sky(_ ctx: inout GraphicsContext, _ size: CGSize) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Self.night, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        // A few faraway stars, twinkling.
        for i in 0..<26 {
            let x = size.width * CGFloat((Double(i) * 0.6180339).truncatingRemainder(dividingBy: 1))
            let y = size.height * 0.5 * CGFloat((Double(i) * 0.4142).truncatingRemainder(dividingBy: 1))
            let tw = 0.35 + 0.35 * sin(t * 1.7 + Double(i))
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)), with: .color(.white.opacity(tw)))
        }
    }

    /// Soft snow falling (faster or slower), drawn as little dots.
    private func snow(_ ctx: inout GraphicsContext, _ size: CGSize, count: Int = 60, speed: Double = 0.05) {
        for i in 0..<count {
            let seed = Double(i) * 0.6180339
            let fall = (t * (speed + 0.03 * (seed * 3).truncatingRemainder(dividingBy: 1)) + seed)
                .truncatingRemainder(dividingBy: 1)
            let x = size.width * CGFloat((seed * 1.37).truncatingRemainder(dividingBy: 1)) + CGFloat(sin(t * 0.8 + seed * 6)) * 14
            let y = size.height * CGFloat(fall) - 10
            let r = 2.5 + 3.5 * CGFloat((seed * 2.3).truncatingRemainder(dividingBy: 1))
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.85)))
        }
    }

    /// The snowy ground: a soft white hill.
    private func ground(_ ctx: inout GraphicsContext, _ size: CGSize, top: CGFloat) {
        var hill = Path()
        hill.move(to: CGPoint(x: 0, y: top + 30))
        hill.addQuadCurve(to: CGPoint(x: size.width, y: top + 10), control: CGPoint(x: size.width * 0.5, y: top - 40))
        hill.addLine(to: CGPoint(x: size.width, y: size.height))
        hill.addLine(to: CGPoint(x: 0, y: size.height))
        hill.closeSubpath()
        ctx.fill(hill, with: .color(Color(hex: 0xEEF4FF)))
    }

    /// A little house: walls, a snowy roof, a door and one window.
    private func house(_ ctx: inout GraphicsContext, at base: CGPoint, width w: CGFloat, wall: Color, lit: Double) {
        let h = w * 0.8
        let body = CGRect(x: base.x - w / 2, y: base.y - h, width: w, height: h)
        ctx.fill(Path(roundedRect: body, cornerRadius: 6), with: .color(wall))
        var roof = Path()
        roof.move(to: CGPoint(x: body.minX - w * 0.1, y: body.minY + 4))
        roof.addLine(to: CGPoint(x: base.x, y: body.minY - w * 0.55))
        roof.addLine(to: CGPoint(x: body.maxX + w * 0.1, y: body.minY + 4))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(Color(hex: 0x7A2E2E)))
        // Snow on the roof.
        var cap = Path()
        cap.move(to: CGPoint(x: base.x - w * 0.28, y: body.minY - w * 0.33))
        cap.addLine(to: CGPoint(x: base.x, y: body.minY - w * 0.55))
        cap.addLine(to: CGPoint(x: base.x + w * 0.28, y: body.minY - w * 0.33))
        cap.closeSubpath()
        ctx.fill(cap, with: .color(.white))
        // The window, glowing when lit.
        let win = CGRect(x: base.x - w * 0.32, y: body.minY + h * 0.22, width: w * 0.3, height: w * 0.26)
        if lit > 0 {
            ctx.fill(Path(ellipseIn: win.insetBy(dx: -w * 0.18, dy: -w * 0.18)), with: .color(Self.windowOn.opacity(0.25 * lit)))
        }
        ctx.fill(Path(roundedRect: win, cornerRadius: 3), with: .color(lit > 0 ? Self.windowOn.opacity(0.4 + 0.6 * lit) : Self.windowOff))
        // The door.
        ctx.fill(Path(roundedRect: CGRect(x: base.x + w * 0.08, y: base.y - h * 0.5, width: w * 0.24, height: h * 0.5),
                      cornerRadius: 4), with: .color(Color(hex: 0x5A3A2A)))
    }

    /// A star shape (5 points) around `centre`.
    static func star(centre c: CGPoint, radius r: CGFloat, inner: CGFloat = 0.42, turn: Double = 0) -> Path {
        var p = Path()
        for i in 0..<10 {
            let rr = i.isMultiple(of: 2) ? r : r * inner
            let a = -Double.pi / 2 + Double(i) * .pi / 5 + turn
            let pt = CGPoint(x: c.x + rr * CGFloat(cos(a)), y: c.y + rr * CGFloat(sin(a)))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    private func glow(_ ctx: inout GraphicsContext, at c: CGPoint, radius r: CGFloat, colour: Color, strength: Double) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [colour.opacity(0.75 * strength), colour.opacity(0)]),
                                       center: c, startRadius: 0, endRadius: r))
    }

    // MARK: 1 and 2: the town (and the star rising)

    private func drawTown(_ ctx: inout GraphicsContext, _ size: CGSize, allLit: Bool) {
        sky(&ctx, size)
        let w = size.width, h = size.height
        if allLit {
            // The big star rises over the town and shines.
            let rise = min(1, age / 2.2)
            let c = CGPoint(x: w * 0.5, y: h * (0.42 - 0.24 * rise))
            glow(&ctx, at: c, radius: 220, colour: Color(hex: 0xFFE9A6), strength: rise)
            for i in 0..<12 {
                let a = Double(i) * .pi / 6 + t * 0.15
                var ray = Path()
                ray.move(to: c)
                ray.addLine(to: CGPoint(x: c.x + 260 * CGFloat(cos(a - 0.04)), y: c.y + 260 * CGFloat(sin(a - 0.04))))
                ray.addLine(to: CGPoint(x: c.x + 260 * CGFloat(cos(a + 0.04)), y: c.y + 260 * CGFloat(sin(a + 0.04))))
                ray.closeSubpath()
                ctx.fill(ray, with: .color(Color(hex: 0xFFF1C2).opacity(0.10 * rise)))
            }
            ctx.fill(Self.star(centre: c, radius: 58 + 4 * CGFloat(sin(t * 2))), with: .color(Color(hex: 0xFFE27A).opacity(rise)))
        }
        let groundTop = h * 0.7
        ground(&ctx, size, top: groundTop)
        let walls: [UInt32] = [0xC9D6EA, 0xE8C9A8, 0xB8D8C8, 0xE6B8B8, 0xD2C4E8]
        for i in 0..<5 {
            let x = w * (0.14 + 0.18 * CGFloat(i))
            let lit = allLit ? 1 : min(1, max(0, (age - 0.6 - Double(i) * 0.5) / 0.4))
            house(&ctx, at: CGPoint(x: x, y: groundTop + 26 + CGFloat(i % 2) * 14), width: w * 0.11,
                  wall: Color(hex: walls[i]), lit: lit)
        }
        snow(&ctx, size)
    }

    // MARK: 3: the paper star lantern (touch) and the tree

    private func lanternCentre(_ size: CGSize) -> CGPoint {
        let sway = CGFloat(sin(t * 1.3)) * 8
        return CGPoint(x: size.width * 0.33 + sway, y: size.height * 0.36)
    }

    private func drawLanternScene(_ ctx: inout GraphicsContext, _ size: CGSize) {
        sky(&ctx, size)
        let w = size.width, h = size.height
        let groundTop = h * 0.74
        ground(&ctx, size, top: groundTop)
        // One big house on the left, with the lantern hanging from its roof.
        house(&ctx, at: CGPoint(x: w * 0.3, y: groundTop + 30), width: w * 0.3, wall: Color(hex: 0xE8C9A8),
              lit: starLit ? 1 : 0.3)
        let c = lanternCentre(size)
        // The string.
        var string = Path()
        string.move(to: CGPoint(x: w * 0.33, y: h * 0.17))
        string.addLine(to: CGPoint(x: c.x, y: c.y - 62))
        ctx.stroke(string, with: .color(.white.opacity(0.6)), lineWidth: 2)
        // The paper star: grey and dark, then glowing gold.
        if starLit { glow(&ctx, at: c, radius: 170, colour: Color(hex: 0xFFD27A), strength: min(1, litAge / 0.5)) }
        let starPath = Self.star(centre: c, radius: 64, inner: 0.5, turn: Double(sin(t * 1.3)) * 0.05)
        ctx.fill(starPath, with: .color(starLit ? Color(hex: 0xFFC93C) : Color(hex: 0x6B7A90)))
        ctx.stroke(starPath, with: .color(starLit ? Color(hex: 0xFFF1C2) : Color(hex: 0x8C9BB0)), lineWidth: 3)
        ctx.fill(Self.star(centre: c, radius: 30, inner: 0.5), with: .color(starLit ? Color(hex: 0xFFF1C2) : Color(hex: 0x56657A)))
        // Its two paper tails.
        for dx: CGFloat in [-14, 14] {
            var tail = Path()
            tail.move(to: CGPoint(x: c.x + dx * 0.6, y: c.y + 36))
            tail.addQuadCurve(to: CGPoint(x: c.x + dx * 1.4, y: c.y + 120),
                              control: CGPoint(x: c.x + dx * 2.4 + CGFloat(sin(t * 2)) * 6, y: c.y + 80))
            ctx.stroke(tail, with: .color(starLit ? Color(hex: 0xC9372C) : Color(hex: 0x56657A)), lineWidth: 6)
        }

        // The tree on the right: dark at first, its lights come on one by one after the star.
        let tx = w * 0.72, tb = groundTop + 40
        let tiers: [(top: CGFloat, bottom: CGFloat, half: CGFloat)] = [(0.20, 0.42, 0.09), (0.32, 0.56, 0.12), (0.45, 0.72, 0.15)]
        for (k, tierSize) in tiers.enumerated() {
            let top = tierSize.top, bottom = tierSize.bottom, half = tierSize.half
            var tier = Path()
            tier.move(to: CGPoint(x: tx, y: h * top))
            tier.addLine(to: CGPoint(x: tx + w * half, y: h * bottom))
            tier.addLine(to: CGPoint(x: tx - w * half, y: h * bottom))
            tier.closeSubpath()
            ctx.fill(tier, with: .color(Color(hex: k == 1 ? 0x2E7D4A : 0x256B3E)))
        }
        ctx.fill(Path(CGRect(x: tx - 16, y: h * 0.72, width: 32, height: tb - h * 0.72)), with: .color(Color(hex: 0x6B4226)))
        let bulbs: [UInt32] = [0xFFC93C, 0xC9372C, 0x5B8DEF, 0xFFFFFF, 0xFF5C8A]
        for i in 0..<14 {
            let f = CGFloat(i) / 13
            let y = h * (0.26 + 0.44 * f)
            let spread = w * (0.04 + 0.1 * f)
            let x = tx + spread * CGFloat(i.isMultiple(of: 2) ? -0.7 : 0.7) * CGFloat(0.5 + 0.5 * sin(Double(i) * 1.7))
            let on = starLit && litAge > 0.8 + Double(i) * 0.15
            let colour = Color(hex: bulbs[i % bulbs.count])
            if on { glow(&ctx, at: CGPoint(x: x, y: y), radius: 18, colour: colour, strength: 0.8 + 0.2 * sin(t * 3 + Double(i))) }
            ctx.fill(Path(ellipseIn: CGRect(x: x - 6, y: y - 6, width: 12, height: 12)),
                     with: .color(on ? colour : Color(hex: 0x1C3A2A)))
        }
        // A star on top, once every light is on.
        let allOn = starLit && litAge > 3.1
        ctx.fill(Self.star(centre: CGPoint(x: tx, y: h * 0.19), radius: 24), with: .color(allOn ? Color(hex: 0xFFE27A) : Color(hex: 0x3A4A5A)))
        // Then gifts and a plum cake under the tree.
        if starLit && litAge > 3.4 {
            let pop = min(1, (litAge - 3.4) / 0.4)
            for (i, item) in ["🎁", "🍰", "🎁"].enumerated() {
                ctx.draw(Text(item).font(.system(size: max(1, 54 * pop))),
                         at: CGPoint(x: tx - 90 + CGFloat(i) * 90, y: tb + 6))
            }
        }
        snow(&ctx, size, count: 40)
    }

    /// The paper star is a real button; a soft ring and a finger say "tap me".
    private func starButton(_ size: CGSize) -> some View {
        let c = lanternCentre(size)
        return ZStack {
            if !starLit && age > 1.2 {
                Circle()
                    .strokeBorder(.white.opacity(0.8), lineWidth: 4)
                    .frame(width: 170, height: 170)
                    .scaleEffect(1 + 0.12 * CGFloat(sin(t * 4)))
                    .opacity(0.5 + 0.4 * sin(t * 4))
                    .allowsHitTesting(false)
                Text("👆")
                    .font(.system(size: 56))
                    .offset(x: 70, y: 70 + 8 * CGFloat(sin(t * 4)))
                    .allowsHitTesting(false)
            }
            Button(action: onTapStar) {
                Color.clear.frame(width: 190, height: 190).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Light the paper star")
            .disabled(starLit)
        }
        .position(c)
    }

    // MARK: 4: giving

    private func drawGiving(_ ctx: inout GraphicsContext, _ size: CGSize) {
        sky(&ctx, size)
        let w = size.width, h = size.height
        let groundTop = h * 0.72
        ground(&ctx, size, top: groundTop)
        let left = CGPoint(x: w * 0.24, y: groundTop + 34)
        let right = CGPoint(x: w * 0.76, y: groundTop + 34)
        house(&ctx, at: left, width: w * 0.2, wall: Color(hex: 0xC9D6EA), lit: 1)
        house(&ctx, at: right, width: w * 0.2, wall: Color(hex: 0xE6B8B8), lit: 1)
        // A gift floats from one window to the other on a gentle arc, and back.
        let phase = (age * 0.32).truncatingRemainder(dividingBy: 2)
        let f = CGFloat(phase < 1 ? phase : 2 - phase)
        let eased = f * f * (3 - 2 * f)
        let from = CGPoint(x: left.x - w * 0.03, y: left.y - w * 0.13)
        let to = CGPoint(x: right.x - w * 0.03, y: right.y - w * 0.13)
        let p = CGPoint(x: from.x + (to.x - from.x) * eased, y: from.y - sin(eased * .pi) * h * 0.28)
        glow(&ctx, at: p, radius: 70, colour: Color(hex: 0xFFE9A6), strength: 0.7)
        ctx.draw(Text("🎁").font(.system(size: 70)), at: p)
        // Little sparkles trailing behind it.
        for i in 1...5 {
            let back = max(0, eased - CGFloat(i) * 0.04 * (phase < 1 ? 1 : -1))
            let q = CGPoint(x: from.x + (to.x - from.x) * back, y: from.y - sin(back * .pi) * h * 0.28)
            ctx.fill(Path(ellipseIn: CGRect(x: q.x - 4, y: q.y - 4, width: 8, height: 8)),
                     with: .color(Color(hex: 0xFFE27A).opacity(1 - Double(i) * 0.18)))
        }
        snow(&ctx, size, count: 40)
    }

    // MARK: 5: under the sea

    private func drawUnderSea(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        // The camera sinks: the water's surface rises from the bottom to the top third.
        let sink = min(1, age / 2.4)
        let eased = sink * sink * (3 - 2 * sink)
        let surface = h * (0.95 - 0.7 * CGFloat(eased))
        sky(&ctx, size)
        let starC = CGPoint(x: w * 0.5, y: max(60, surface - h * 0.16))
        glow(&ctx, at: starC, radius: 120, colour: Color(hex: 0xFFE9A6), strength: 0.8)
        ctx.fill(Self.star(centre: starC, radius: 30), with: .color(Color(hex: 0xFFE27A)))
        // The sea: dark and empty, waiting.
        var sea = Path()
        sea.move(to: CGPoint(x: 0, y: surface))
        let waves = 6
        for i in 0..<waves {
            let x0 = w * CGFloat(i) / CGFloat(waves)
            let x1 = w * CGFloat(i + 1) / CGFloat(waves)
            sea.addQuadCurve(to: CGPoint(x: x1, y: surface),
                             control: CGPoint(x: (x0 + x1) / 2, y: surface + CGFloat(sin(t * 1.5 + Double(i))) * 12))
        }
        sea.addLine(to: CGPoint(x: w, y: h))
        sea.addLine(to: CGPoint(x: 0, y: h))
        sea.closeSubpath()
        ctx.fill(sea, with: .linearGradient(Gradient(colors: [Color(hex: 0x1F5F8B), Color(hex: 0x0B2540)]),
                                            startPoint: CGPoint(x: 0, y: surface), endPoint: CGPoint(x: 0, y: h)))
        // The star's light, wobbling down through the water.
        for i in 0..<5 {
            let x = starC.x + CGFloat(i - 2) * 40 + CGFloat(sin(t + Double(i))) * 10
            var ray = Path()
            ray.move(to: CGPoint(x: x - 10, y: surface))
            ray.addLine(to: CGPoint(x: x + 10, y: surface))
            ray.addLine(to: CGPoint(x: x + 60 + CGFloat(i) * 10, y: h))
            ray.addLine(to: CGPoint(x: x - 60 - CGFloat(i) * 10, y: h))
            ray.closeSubpath()
            ctx.fill(ray, with: .color(Color(hex: 0xFFF1C2).opacity(0.05 + 0.03 * sin(t * 2 + Double(i)))))
        }
        // The star's reflection, twinkling on the surface.
        ctx.fill(Self.star(centre: CGPoint(x: starC.x, y: surface + 26), radius: 14),
                 with: .color(Color(hex: 0xFFE27A).opacity(0.5 + 0.4 * sin(t * 3))))
        // A few bubbles rising.
        for i in 0..<10 {
            let seed = Double(i) * 0.6180339
            let rise = (t * 0.08 + seed).truncatingRemainder(dividingBy: 1)
            let y = h - (h - surface) * CGFloat(rise)
            let x = w * CGFloat((seed * 1.7).truncatingRemainder(dividingBy: 1))
            let r = 4 + 6 * CGFloat((seed * 2.9).truncatingRemainder(dividingBy: 1))
            ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                       with: .color(.white.opacity(0.35)), lineWidth: 1.5)
        }
    }
}

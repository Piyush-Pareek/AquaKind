import AppKit
import Foundation

// Places in the story: the child's room with the tank (bowl → small tank →
// big tank → reef), the river (stormy or sunny), the puddle, Aqua Art, and
// the title cards.

enum TankKind { case bowl, small, big, reef }

struct TankOptions {
    var night: Double = 0          // 0 day … 1 bedtime dark
    var overgrown: Double = 0      // extra plants to trim (chapter 3)
    var waterLevel: Double = 1     // 1 full; lower while changing water
    var sandDig: Double = 0        // sand puffs (treasure)
    var zoom: CGFloat = 1
}

/// The water area of each tank, where fish swim.
func waterRect(_ kind: TankKind) -> CGRect {
    switch kind {
    case .bowl: CGRect(x: 640, y: 300, width: 640, height: 520)
    case .small: CGRect(x: 400, y: 200, width: 1120, height: 640)
    case .big, .reef: CGRect(x: 170, y: 120, width: 1580, height: 780)
    }
}

private func tankShape(_ kind: TankKind) -> CGPath {
    switch kind {
    case .bowl:
        let p = CGMutablePath()
        let ctr = P(960, 580), r: CGFloat = 330
        // A round bowl with an open top.
        let topY: CGFloat = 300
        let dx = sqrt(r * r - (ctr.y - topY) * (ctr.y - topY))
        p.move(to: P(ctr.x - dx, topY))
        p.addArc(center: ctr, radius: r, startAngle: atan2(topY - ctr.y, -dx), endAngle: atan2(topY - ctr.y, dx), clockwise: true)
        p.closeSubpath()
        return p
    default:
        return CGPath(roundedRect: waterRect(kind), cornerWidth: 26, cornerHeight: 26, transform: nil)
    }
}

/// The child's room: a warm wall, a window, a wooden table.
func room(_ c: CGContext, t: Double, night: Double) {
    homeRoom(c, t: t, evening: night > 0.3)
}

/// The older flat room (kept for reference).
func flatRoom(_ c: CGContext, t: Double, night: Double) {
    linear(c, [rgb(0xFFF1DE), rgb(0xFBE0C4)], from: P(0, 0), to: P(0, H))
    // Window
    let win = CGRect(x: 1640, y: 60, width: 230, height: 300)
    if night > 0.5 {
        linear(c, [rgb(0x1B2340), rgb(0x2F3F6E)], from: P(0, win.minY), to: P(0, win.maxY))
    } else {
        linear(c, [rgb(0x8FD3FF), rgb(0xD9F3FF)], from: P(0, win.minY), to: P(0, win.maxY))
    }
    c.saveGState(); c.clip(to: win)
    if night > 0.5 {
        emoji(c, "🌙", P(win.midX + 30, win.minY + 90), 80)
        twinkles(c, in: win.insetBy(dx: 10, dy: 10), t: t, count: 6, seed: 41)
    } else {
        fillEllipse(c, circle(P(win.midX + 40, win.minY + 80), 46), rgb(C.sunshine))
        fillEllipse(c, CGRect(x: win.minX + 20 + CGFloat(t * 8).truncatingRemainder(dividingBy: 200), y: win.minY + 170, width: 110, height: 40), rgb(0xFFFFFF, 0.9))
    }
    c.restoreGState()
    c.setStrokeColor(rgb(0xB9885E)); c.setLineWidth(14); c.stroke(win)
    c.setLineWidth(8); c.move(to: P(win.midX, win.minY)); c.addLine(to: P(win.midX, win.maxY))
    c.move(to: P(win.minX, win.midY)); c.addLine(to: P(win.maxX, win.midY)); c.strokePath()
    // Table
    fillRect(c, CGRect(x: 0, y: 930, width: W, height: 150), rgb(0xC98B5A))
    fillRect(c, CGRect(x: 0, y: 930, width: W, height: 18), rgb(0xA86E44))
    for i in 0..<6 { fillRect(c, CGRect(x: CGFloat(i) * 360 + 80, y: 990 + CGFloat(i % 2) * 30, width: 200, height: 5), rgb(0xA86E44, 0.5)) }
}

/// Draws the room and the tank, with `inside` drawn in the water.
func tankScene(_ c: CGContext, _ kind: TankKind, t: Double, _ o: TankOptions = TankOptions(), inside: (CGContext, CGRect) -> Void) {
    room(c, t: t, night: o.night)
    let shape = tankShape(kind)
    let r = waterRect(kind)
    // Stand / shadow
    fillEllipse(c, CGRect(x: r.minX - 30, y: r.maxY - 10, width: r.width + 60, height: 60), rgb(0x000000, 0.12))
    if kind != .bowl {
        fillRect(c, CGRect(x: r.minX - 20, y: r.maxY, width: r.width + 40, height: 34), rgb(C.ink))
    }

    c.saveGState()
    c.addPath(shape); c.clip()
    // Air above the water, then the water.
    let airGap: CGFloat = kind == .bowl ? 40 : 36
    let surface = r.minY + airGap + CGFloat(1 - o.waterLevel) * r.height * 0.9
    fillRect(c, r.insetBy(dx: -400, dy: -400), rgb(0xEAF8FF))
    c.saveGState()
    c.clip(to: CGRect(x: r.minX - 400, y: surface, width: r.width + 800, height: r.height + 800))
    let deep = o.night > 0 ? 1.0 - 0.55 * o.night : 1.0
    linear(c, [rgb(C.waterTop), rgb(C.waterMid), rgb(C.waterDeep)], from: P(0, surface), to: P(0, r.maxY))
    // Light rays
    if o.night < 0.6 {
        for i in 0..<5 {
            let x = r.minX + CGFloat(i) * r.width / 5 + CGFloat(sin(t * 0.6 + Double(i))) * 40
            let ray = CGMutablePath()
            ray.move(to: P(x, surface)); ray.addLine(to: P(x + 90, surface)); ray.addLine(to: P(x + 240, r.maxY)); ray.addLine(to: P(x + 60, r.maxY))
            c.addPath(ray); c.setFillColor(rgb(0xFFFFFF, 0.10 * (1 - o.night))); c.fillPath()
        }
    }
    if o.night > 0.3 { deferredJellies = [] }
    sandAndPlants(c, kind, r, t: t, o)
    risingBubbles(c, in: CGRect(x: r.minX + 40, y: surface, width: r.width - 80, height: r.maxY - surface), t: t,
                  count: kind == .bowl ? 8 : 16, seed: 3, alpha: 0.7)
    inside(c, r)
    // Surface line
    let wave = CGMutablePath()
    wave.move(to: P(r.minX - 10, surface))
    var x = r.minX - 10
    while x < r.maxX + 20 { wave.addLine(to: P(x, surface + CGFloat(sin(Double(x) / 40 + t * 2)) * 5)); x += 20 }
    c.addPath(wave); c.setStrokeColor(rgb(0xFFFFFF, 0.8)); c.setLineWidth(5); c.strokePath()
    if deep < 1 { fillRect(c, r.insetBy(dx: -400, dy: -400), rgb(0x0B1A3A, CGFloat(1 - deep))) }
    c.restoreGState()
    // Glass shine
    let shine = CGMutablePath()
    shine.move(to: P(r.minX + 60, r.minY + 60)); shine.addLine(to: P(r.minX + 120, r.minY + 60))
    shine.addLine(to: P(r.minX + 40, r.minY + 300)); shine.addLine(to: P(r.minX + 20, r.minY + 300))
    c.addPath(shine); c.setFillColor(rgb(0xFFFFFF, 0.35)); c.fillPath()
    c.restoreGState()

    // Glass outline and rim
    c.addPath(shape); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(7); c.strokePath()
    if kind == .bowl {
        let rim = CGRect(x: 960 - 236, y: 288, width: 472, height: 28)
        c.addPath(CGPath(roundedRect: rim, cornerWidth: 14, cornerHeight: 14, transform: nil))
        c.setFillColor(rgb(0xD6F3FF)); c.fillPath()
        c.addPath(CGPath(roundedRect: rim, cornerWidth: 14, cornerHeight: 14, transform: nil)); c.strokePath()
    } else {
        fillRect(c, CGRect(x: r.minX - 16, y: r.minY - 14, width: r.width + 32, height: 26), rgb(C.ink))
    }
    if o.night > 0 { fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(0x0A1230, CGFloat(0.5 * o.night))) }
    // Night lights: the jellyfish glow on top of the darkness.
    if let glowing = deferredJellies {
        deferredJellies = nil
        c.saveGState()
        c.addPath(shape); c.clip()
        for j in glowing { drawJelly(c, at: j.p, scale: j.s, time: j.t, color: j.color, alpha: j.alpha) }
        c.restoreGState()
    }
}

private func sandAndPlants(_ c: CGContext, _ kind: TankKind, _ r: CGRect, t: Double, _ o: TankOptions) {
    let sandTop = r.maxY - (kind == .bowl ? 80 : 110)
    // Plants behind (sway)
    let plantCount = kind == .bowl ? 2 : (kind == .small ? 4 : 7)
    for i in 0..<plantCount {
        let x = r.minX + 60 + CGFloat(i) / CGFloat(max(1, plantCount - 1)) * (r.width - 120)
        let tall = (kind == .bowl ? 170 : 260) + rnd(i, 51) * 120
        weed(c, base: P(x, sandTop + 30), height: tall, t: t + Double(i), color: i % 2 == 0 ? C.leaf : C.leafDark)
    }
    if o.overgrown > 0.01 {
        for i in 0..<10 {
            let x = r.minX + 40 + rnd(i, 61) * (r.width - 80)
            weed(c, base: P(x, sandTop + 30), height: CGFloat(o.overgrown) * (r.height * 0.85), t: t + Double(i) * 0.7,
                 color: i % 2 == 0 ? C.leafDark : C.leaf, width: 26)
        }
    }
    // Sand
    let sand = CGMutablePath()
    sand.move(to: P(r.minX - 20, r.maxY + 20))
    var x = r.minX - 20
    while x <= r.maxX + 40 { sand.addLine(to: P(x, sandTop + CGFloat(sin(Double(x) / 90)) * 12)); x += 30 }
    sand.addLine(to: P(r.maxX + 40, r.maxY + 20)); sand.closeSubpath()
    c.addPath(sand); c.setFillColor(rgb(C.sand)); c.fillPath()
    for i in 0..<Int(r.width / 18) {
        fillEllipse(c, circle(P(r.minX + rnd(i, 71) * r.width, sandTop + 30 + rnd(i, 72) * 90), 3 + rnd(i, 73) * 3), rgb(0xD9B96A))
    }
    // Rocks
    fillEllipse(c, CGRect(x: r.minX + r.width * 0.12, y: sandTop - 20, width: 150, height: 80), rgb(C.rock))
    fillEllipse(c, CGRect(x: r.minX + r.width * 0.17, y: sandTop - 40, width: 100, height: 70), rgb(C.rockLight))
    if kind == .reef {
        for i in 0..<5 {
            let bx = r.minX + 160 + CGFloat(i) * (r.width - 320) / 4
            coral(c, base: P(bx, sandTop + 20), size: 120 + rnd(i, 81) * 80, color: [C.coralPlant, C.pink, C.tangerine, C.violet, C.coral][i])
        }
        emoji(c, "🐚", P(r.minX + r.width * 0.42, sandTop + 50), 60)
        emoji(c, "⭐️", P(r.minX + r.width * 0.7, sandTop + 60), 54)
        twinkles(c, in: CGRect(x: r.minX, y: sandTop, width: r.width, height: 90), t: t, count: 10, seed: 91)
    }
    if o.sandDig > 0 {
        for i in 0..<26 {
            let k = (o.sandDig * 3 + Double(rnd(i, 101))).truncatingRemainder(dividingBy: 1)
            let p = P(r.midX + (rnd(i, 102) - 0.5) * 300, sandTop + 10 - CGFloat(k) * 160)
            fillEllipse(c, circle(p, 10 + CGFloat(k) * 18), rgb(C.sand, CGFloat(0.9 * (1 - k))))
        }
    }
}

func weed(_ c: CGContext, base: CGPoint, height: CGFloat, t: Double, color: UInt32, width: CGFloat = 22) {
    let p = CGMutablePath()
    p.move(to: base)
    let segments = 8
    for k in 1...segments {
        let f = CGFloat(k) / CGFloat(segments)
        p.addLine(to: P(base.x + CGFloat(sin(t * 1.4 + Double(f) * 3)) * 26 * f, base.y - height * f))
    }
    c.setLineCap(.round); c.setLineJoin(.round)
    c.addPath(p); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(width + 8); c.strokePath()
    c.addPath(p); c.setStrokeColor(rgb(color)); c.setLineWidth(width); c.strokePath()
}

func coral(_ c: CGContext, base: CGPoint, size: CGFloat, color: UInt32) {
    func branch(_ p: CGPoint, _ angle: Double, _ len: CGFloat, _ depth: Int, _ path: CGMutablePath) {
        let q = P(p.x + CGFloat(cos(angle)) * len, p.y + CGFloat(sin(angle)) * len)
        path.move(to: p); path.addLine(to: q)
        if depth > 0 {
            branch(q, angle - 0.45, len * 0.7, depth - 1, path)
            branch(q, angle + 0.45, len * 0.7, depth - 1, path)
        }
    }
    let path = CGMutablePath()
    branch(base, -.pi / 2, size * 0.45, 3, path)
    c.setLineCap(.round)
    c.addPath(path); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(26); c.strokePath()
    c.addPath(path); c.setStrokeColor(rgb(color)); c.setLineWidth(18); c.strokePath()
}

// MARK: - The river

struct RiverOptions {
    var storm = false
    var festival = false
    var pipes = false
    var flashes: [Double] = []
    var current: Double = 0   // streaks in the water
}

let riverSurface: CGFloat = 360

func river(_ c: CGContext, t: Double, _ o: RiverOptions = RiverOptions(), inside: (CGContext) -> Void) {
    // Sky
    if o.storm {
        linear(c, [rgb(0x141C2C), rgb(0x2E3D56)], from: P(0, 0), to: P(0, riverSurface))
        for i in 0..<6 {
            let x = (CGFloat(i) * 380 + CGFloat(t) * 30).truncatingRemainder(dividingBy: W + 400) - 200
            fillEllipse(c, CGRect(x: x, y: 30 + rnd(i, 5) * 120, width: 420, height: 120), rgb(0x0E1420, 0.8))
        }
    } else {
        linear(c, [rgb(0x7CC8FF), rgb(0xDDF4FF)], from: P(0, 0), to: P(0, riverSurface))
        fillEllipse(c, circle(P(1620, 110), 70), rgb(C.sunshine))
        for i in 0..<12 {
            let a = Double(i) / 12 * 2 * .pi + t * 0.3
            c.move(to: P(1620 + CGFloat(cos(a)) * 90, 110 + CGFloat(sin(a)) * 90))
            c.addLine(to: P(1620 + CGFloat(cos(a)) * 125, 110 + CGFloat(sin(a)) * 125))
        }
        c.setStrokeColor(rgb(C.sunshine)); c.setLineWidth(8); c.setLineCap(.round); c.strokePath()
        for i in 0..<3 {
            let x = (CGFloat(i) * 700 + CGFloat(t) * 20).truncatingRemainder(dividingBy: W + 400) - 200
            fillEllipse(c, CGRect(x: x, y: 60 + CGFloat(i) * 50, width: 230, height: 64), rgb(0xFFFFFF, 0.95))
        }
        // Hills and banks
        fillEllipse(c, CGRect(x: -200, y: 250, width: 900, height: 260), rgb(0x8ED081))
        fillEllipse(c, CGRect(x: 1100, y: 240, width: 1100, height: 280), rgb(0x7CC46F))
    }
    if o.festival {
        let colors = [C.coral, C.sunshine, C.mint, C.violet, C.pink, C.sky]
        let rope = CGMutablePath(); rope.move(to: P(0, 60)); rope.addQuadCurve(to: P(W, 60), control: P(W / 2, 200))
        c.addPath(rope); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(4); c.strokePath()
        for i in 0..<16 {
            let u = (CGFloat(i) + 0.5) / 16
            let x = u * W, y = 60 + 4 * u * (1 - u) * 70
            let flag = CGMutablePath(); flag.move(to: P(x - 30, y)); flag.addLine(to: P(x + 30, y)); flag.addLine(to: P(x, y + 64)); flag.closeSubpath()
            c.addPath(flag); c.setFillColor(rgb(colors[i % colors.count])); c.fillPath()
            c.addPath(flag); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(3); c.strokePath()
        }
    }

    // Water
    let amp: CGFloat = o.storm ? 26 : 8
    let surf = CGMutablePath()
    surf.move(to: P(-10, H + 10))
    var x: CGFloat = -10
    while x <= W + 20 {
        surf.addLine(to: P(x, riverSurface + CGFloat(sin(Double(x) / (o.storm ? 70 : 110) + t * (o.storm ? 4 : 1.5))) * amp)); x += 16
    }
    surf.addLine(to: P(W + 20, H + 10)); surf.closeSubpath()
    c.saveGState()
    c.addPath(surf); c.clip()
    if o.storm {
        linear(c, [rgb(0x3A5A78), rgb(0x1A3048)], from: P(0, riverSurface), to: P(0, H))
    } else {
        linear(c, [rgb(0x7FDDEB), rgb(0x3FB0CF), rgb(0x2B8DB0)], from: P(0, riverSurface), to: P(0, H))
        for i in 0..<5 {
            let rx = CGFloat(i) * 420 + CGFloat(sin(t * 0.5 + Double(i))) * 40
            let ray = CGMutablePath(); ray.move(to: P(rx, riverSurface)); ray.addLine(to: P(rx + 100, riverSurface))
            ray.addLine(to: P(rx + 260, H)); ray.addLine(to: P(rx + 60, H))
            c.addPath(ray); c.setFillColor(rgb(0xFFFFFF, 0.08)); c.fillPath()
        }
    }
    // Riverbed pebbles and reeds
    fillRect(c, CGRect(x: 0, y: 980, width: W, height: 120), rgb(o.storm ? 0x4A4A3C : 0xC9B27A))
    for i in 0..<40 {
        fillEllipse(c, CGRect(x: rnd(i, 111) * W, y: 965 + rnd(i, 112) * 50, width: 40 + rnd(i, 113) * 50, height: 26 + rnd(i, 114) * 18),
                    rgb([C.rock, C.rockLight, 0x8E99A8][i % 3], o.storm ? 0.6 : 1))
    }
    for i in 0..<9 {
        let bx: CGFloat = i < 5 ? CGFloat(i) * 60 + 20 : W - CGFloat(i - 5) * 60 - 40
        weed(c, base: P(bx, 1000), height: 300 + rnd(i, 121) * 200, t: t + Double(i), color: o.storm ? 0x2E5A44 : C.leafDark, width: 18)
    }
    if o.pipes {
        let pipe = CGRect(x: -20, y: 740, width: W + 40, height: 90)
        fillRect(c, pipe, rgb(0x9AA7B6)); fillRect(c, CGRect(x: -20, y: 750, width: W + 40, height: 16), rgb(0xC9D3DE))
        c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5); c.stroke(pipe)
        for i in 0..<6 { fillRect(c, CGRect(x: CGFloat(i) * 360 + 100, y: 728, width: 34, height: 114), rgb(0x7E8B9A)) }
    }
    if o.current > 0 {
        c.setStrokeColor(rgb(0xFFFFFF, 0.35 * CGFloat(o.current))); c.setLineWidth(5); c.setLineCap(.round)
        for i in 0..<40 {
            let speed = 900 + rnd(i, 131) * 700
            let sx = (CGFloat(t) * speed + rnd(i, 132) * W).truncatingRemainder(dividingBy: W + 400) - 200
            let sy = riverSurface + 60 + rnd(i, 133) * 560
            c.move(to: P(sx, sy)); c.addLine(to: P(sx + 160, sy + CGFloat(sin(t * 3 + Double(i))) * 10))
        }
        c.strokePath()
    }
    risingBubbles(c, in: CGRect(x: 0, y: riverSurface + 20, width: W, height: 600), t: t, count: 14, seed: 5, alpha: 0.5)
    inside(c)
    c.restoreGState()
    c.addPath(surf); c.setStrokeColor(rgb(0xFFFFFF, o.storm ? 0.4 : 0.8)); c.setLineWidth(5); c.strokePath()

    if o.storm {
        rain(c, t: t)
        lightning(c, t: t, at: o.flashes)
        fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(0x0A1020, 0.18))
    }
}

// MARK: - The puddle (the morning after the storm)

func puddle(_ c: CGContext, t: Double, inside: (CGContext, CGRect) -> Void) {
    linear(c, [rgb(0xC9D8E6), rgb(0xEEF2F5)], from: P(0, 0), to: P(0, 520))
    for i in 0..<4 {
        fillEllipse(c, CGRect(x: CGFloat(i) * 520 - 100 + CGFloat(t * 6), y: 70 + CGFloat(i % 2) * 60, width: 420, height: 110), rgb(0xFFFFFF, 0.8))
    }
    fillEllipse(c, CGRect(x: -300, y: 380, width: 1300, height: 400), rgb(0x8EB879))
    fillEllipse(c, CGRect(x: 900, y: 360, width: 1400, height: 420), rgb(0x7FAE6C))
    fillRect(c, CGRect(x: 0, y: 520, width: W, height: H - 520), rgb(0x9B7A55))
    for i in 0..<60 {
        let x = rnd(i, 141) * W, y = 540 + rnd(i, 142) * 520
        fillEllipse(c, CGRect(x: x, y: y, width: 18 + rnd(i, 143) * 20, height: 10), rgb(0x7F6244))
    }
    for i in 0..<14 {
        let x = rnd(i, 151) * W
        weed(c, base: P(x, 560), height: 50 + rnd(i, 152) * 30, t: t * 0.4 + Double(i), color: C.leaf, width: 10)
    }
    let pud = CGRect(x: 520, y: 600, width: 880, height: 330)
    c.saveGState()
    c.addEllipse(in: pud); c.clip()
    linear(c, [rgb(0xA9C7DA), rgb(0x7FA6C0)], from: P(0, pud.minY), to: P(0, pud.maxY))
    inside(c, pud)
    c.restoreGState()
    c.setStrokeColor(rgb(0x6E5236)); c.setLineWidth(10); c.strokeEllipse(in: pud)
    fillEllipse(c, CGRect(x: pud.minX + 120, y: pud.minY + 30, width: 260, height: 26), rgb(0xFFFFFF, 0.45))
}

// MARK: - Aqua Art

func artStudio(_ c: CGContext, t: Double) {
    fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(0xFFF6EA))
    for i in 0..<30 { for j in 0..<17 { fillEllipse(c, circle(P(CGFloat(i) * 66 + 30, CGFloat(j) * 66 + 30), 2.5), rgb(0xE8D8C0)) } }
    let card = CGRect(x: 360, y: 150, width: 1200, height: 700)
    c.setShadow(offset: CGSize(width: 0, height: 10), blur: 0, color: rgb(C.ink, 0.25))
    c.addPath(CGPath(roundedRect: card, cornerWidth: 40, cornerHeight: 40, transform: nil)); c.setFillColor(rgb(0xFFFFFF)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.addPath(CGPath(roundedRect: card, cornerWidth: 40, cornerHeight: 40, transform: nil)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(6); c.strokePath()
    drawLabel(c, "Aqua Art 🎨", at: P(960, 90), size: 64)
    let colors = [C.coral, C.sunshine, C.mint, C.sky, C.violet, C.pink, C.leaf]
    for (i, col) in colors.enumerated() {
        let p = P(660 + CGFloat(i) * 100, 940)
        fillEllipse(c, circle(p, 38), rgb(col)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5); c.strokeEllipse(in: circle(p, 38))
    }
}

// MARK: - Title cards

func titleBackground(_ c: CGContext, t: Double, night: Bool = false) {
    if night {
        linear(c, [rgb(0x1B2A55), rgb(0x0E1730)], from: P(0, 0), to: P(0, H))
    } else {
        linear(c, [rgb(C.waterTop), rgb(C.waterMid), rgb(0x2E9CC2)], from: P(0, 0), to: P(0, H))
    }
    for i in 0..<6 {
        let x = CGFloat(i) * 380 + CGFloat(sin(t * 0.5 + Double(i))) * 50
        let ray = CGMutablePath(); ray.move(to: P(x, 0)); ray.addLine(to: P(x + 120, 0)); ray.addLine(to: P(x + 300, H)); ray.addLine(to: P(x + 80, H))
        c.addPath(ray); c.setFillColor(rgb(0xFFFFFF, 0.08)); c.fillPath()
    }
    risingBubbles(c, in: CGRect(x: 0, y: 0, width: W, height: H), t: t, count: 30, seed: 17, alpha: 0.6)
    fillRect(c, CGRect(x: 0, y: 960, width: W, height: 120), rgb(C.sand))
    for i in 0..<8 { weed(c, base: P(CGFloat(i) * 260 + 60, 990), height: 180 + rnd(i, 3) * 160, t: t + Double(i), color: i % 2 == 0 ? C.leaf : C.leafDark) }
}

func chapterCard(_ c: CGContext, t: Double, number: Int, title: String, art: String, night: Bool) {
    titleBackground(c, t: t, night: night)
    let k = easeOutBack(t / 0.8)
    let card = CGRect(x: 460, y: 250, width: 1000, height: 520)
    c.saveGState()
    c.translateBy(x: card.midX, y: card.midY); c.scaleBy(x: CGFloat(k), y: CGFloat(k)); c.translateBy(x: -card.midX, y: -card.midY)
    c.setShadow(offset: CGSize(width: 0, height: 12), blur: 0, color: rgb(C.ink, 0.35))
    c.addPath(CGPath(roundedRect: card, cornerWidth: 48, cornerHeight: 48, transform: nil)); c.setFillColor(rgb(C.cream)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.addPath(CGPath(roundedRect: card, cornerWidth: 48, cornerHeight: 48, transform: nil)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(7); c.strokePath()
    let pill = CGRect(x: card.midX - 150, y: card.minY - 36, width: 300, height: 72)
    c.addPath(CGPath(roundedRect: pill, cornerWidth: 36, cornerHeight: 36, transform: nil)); c.setFillColor(rgb(C.sunshine)); c.fillPath()
    c.addPath(CGPath(roundedRect: pill, cornerWidth: 36, cornerHeight: 36, transform: nil)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(6); c.strokePath()
    drawLabel(c, "Chapter \(number)", at: P(card.midX, pill.midY), size: 44)
    emoji(c, art, P(card.midX, card.minY + 200), 150)
    drawText(c, title, in: CGRect(x: card.minX + 40, y: card.minY + 330, width: card.width - 80, height: 160), size: 84, color: rgb(C.ink))
    c.restoreGState()
}

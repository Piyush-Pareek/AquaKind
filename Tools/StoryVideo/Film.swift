import AppKit
import Foundation

// The AquaKind film for parents: a scene they know, the research ("it's not
// just you"), the screen-time insight, AquaKind as the answer, a day with
// Aarav, the game, the Parent corner, the story of Bubbles, and the close.
// Every number comes with its source on screen.

// MARK: - Modern look

/// Big soft colour blobs drifting slowly: a calm, modern background.
func meshBackground(_ c: CGContext, t: Double, palette: [UInt32], base: UInt32) {
    fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(base))
    for (i, col) in palette.enumerated() {
        let p = P(W * (0.2 + 0.6 * rnd(i, 401)) + CGFloat(sin(t * 0.25 + Double(i) * 1.7)) * 160,
                  H * (0.2 + 0.6 * rnd(i, 402)) + CGFloat(cos(t * 0.2 + Double(i))) * 120)
        radial(c, [rgb(col, 0.85), rgb(col, 0)], at: p, radius: 760)
    }
}

/// Floating soft lights in front of a scene.
func bokeh(_ c: CGContext, t: Double, count: Int = 14, warm: Bool = true) {
    for i in 0..<count {
        let p = P((rnd(i, 411) * W + CGFloat(t * 12) * (rnd(i, 412) - 0.5) * 4).truncatingRemainder(dividingBy: W),
                  rnd(i, 413) * H + CGFloat(sin(t * 0.5 + Double(i))) * 20)
        let r = 30 + rnd(i, 414) * 70
        let a = 0.06 + 0.08 * CGFloat(0.5 + 0.5 * sin(t + Double(i)))
        radial(c, [rgb(warm ? 0xFFE7B8 : 0xCFEFFF, a), rgb(warm ? 0xFFE7B8 : 0xCFEFFF, 0)], at: p, radius: r)
    }
}

/// A gentle vignette, like a film camera.
func cinematic(_ c: CGContext) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [rgb(0, 0), rgb(0, 0.22)] as CFArray, locations: [0.6, 1])!
    c.drawRadialGradient(g, startCenter: P(W / 2, H / 2), startRadius: 0, endCenter: P(W / 2, H / 2), endRadius: 1150, options: [.drawsAfterEndLocation])
}

/// A clean white card with a soft shadow.
func glassCard(_ c: CGContext, _ r: CGRect, pop: Double = 1, fill: UInt32 = 0xFFFFFF, alpha: CGFloat = 0.95) {
    let s = CGFloat(0.9 + 0.1 * easeOutBack(pop))
    c.setAlpha(CGFloat(min(1, pop * 2)))
    c.translateBy(x: r.midX, y: r.midY); c.scaleBy(x: s, y: s); c.translateBy(x: -r.midX, y: -r.midY)
    let path = CGPath(roundedRect: r, cornerWidth: 36, cornerHeight: 36, transform: nil)
    c.setShadow(offset: CGSize(width: 0, height: 18), blur: 50, color: rgb(0x0B2540, 0.22))
    c.addPath(path); c.setFillColor(rgb(fill, alpha)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.addPath(path); c.setStrokeColor(rgb(0xFFFFFF, 0.9)); c.setLineWidth(2); c.strokePath()
}

/// A modern rounded label.
func chip(_ c: CGContext, _ text: String, at p: CGPoint, size: CGFloat = 36, fill: UInt32 = 0xFFFFFF, ink: UInt32 = C.ink, alpha: CGFloat = 1) {
    guard alpha > 0.001 else { return }
    let ts = measure(text, size: size, width: 1600)
    let r = CGRect(x: p.x - ts.width / 2 - 34, y: p.y - ts.height / 2 - 14, width: ts.width + 68, height: ts.height + 28)
    c.saveGState(); c.setAlpha(alpha)
    let path = CGPath(roundedRect: r, cornerWidth: r.height / 2, cornerHeight: r.height / 2, transform: nil)
    c.setShadow(offset: CGSize(width: 0, height: 10), blur: 30, color: rgb(0x0B2540, 0.22))
    c.addPath(path); c.setFillColor(rgb(fill)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    drawText(c, text, in: CGRect(x: r.minX + 34, y: r.minY + 14, width: ts.width, height: ts.height + 4), size: size, color: rgb(ink))
    c.restoreGState()
}

/// Big words that rise and fade in, one line at a time.
func kinetic(_ c: CGContext, t: Double, lines: [(String, Double)], centreY: CGFloat, size: CGFloat, color: UInt32 = 0xFFFFFF,
             accent: Int? = nil) {
    let gap = size * 1.25
    let top = centreY - gap * CGFloat(lines.count - 1) / 2
    for (i, l) in lines.enumerated() {
        let k = step(t, l.1, l.1 + 0.55)
        guard k > 0 else { continue }
        let y = top + CGFloat(i) * gap + CGFloat(1 - k) * 40
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: 6), blur: 24, color: rgb(0, 0.3))
        drawLabel(c, l.0, at: P(W / 2, y), size: size, color: rgb(i == accent ? C.sunshine : color), alpha: CGFloat(k))
        c.restoreGState()
    }
}

// MARK: - Logo

/// The AquaKind app icon: Bubbles in a rounded tank with a heart bubble.
func drawLogoIcon(_ c: CGContext, centre p: CGPoint, size: CGFloat, t: Double) {
    let r = CGRect(x: p.x - size / 2, y: p.y - size / 2, width: size, height: size)
    let shape = CGPath(roundedRect: r, cornerWidth: size * 0.24, cornerHeight: size * 0.24, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: size * 0.06), blur: size * 0.15, color: rgb(0x0B2540, 0.35))
    c.addPath(shape); c.setFillColor(rgb(C.waterMid)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(shape); c.clip()
    linear(c, [rgb(0xA8E6F2), rgb(C.waterMid), rgb(0x2F9FC4)], from: P(0, r.minY), to: P(0, r.maxY))
    radial(c, [rgb(0xFFFFFF, 0.5), rgb(0xFFFFFF, 0)], at: P(r.minX + size * 0.3, r.minY + size * 0.15), radius: size * 0.6)
    let sand = CGMutablePath()
    sand.move(to: P(r.minX, r.maxY)); sand.addLine(to: P(r.minX, r.maxY - size * 0.16))
    sand.addQuadCurve(to: P(r.maxX, r.maxY - size * 0.13), control: P(r.midX, r.maxY - size * 0.26))
    sand.addLine(to: P(r.maxX, r.maxY)); sand.closeSubpath()
    c.addPath(sand); c.setFillColor(rgb(C.sand)); c.fillPath()
    weed(c, base: P(r.minX + size * 0.16, r.maxY - size * 0.1), height: size * 0.34, t: t, color: C.leaf, width: size * 0.045)
    weed(c, base: P(r.maxX - size * 0.14, r.maxY - size * 0.08), height: size * 0.26, t: t + 1, color: C.leafDark, width: size * 0.045)
    drawBigFish(c, FishLook(at: P(r.midX - size * 0.02, r.midY + size * 0.02 + CGFloat(sin(t * 1.8)) * size * 0.015),
                            scale: size / 330, time: t, paint: .classic, mood: .giggle))
    let hb = P(r.midX + size * 0.3, r.minY + size * 0.24 - CGFloat(sin(t * 1.4)) * size * 0.02)
    fillEllipse(c, circle(hb, size * 0.1), rgb(0xFFFFFF, 0.35))
    c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(size * 0.012); c.strokeEllipse(in: circle(hb, size * 0.1))
    emoji(c, "💛", hb, size * 0.11)
    // Glossy top
    let gloss = CGMutablePath()
    gloss.move(to: P(r.minX, r.minY)); gloss.addLine(to: P(r.maxX, r.minY)); gloss.addLine(to: P(r.maxX, r.minY + size * 0.18))
    gloss.addQuadCurve(to: P(r.minX, r.minY + size * 0.34), control: P(r.midX, r.minY + size * 0.36)); gloss.closeSubpath()
    c.addPath(gloss); c.setFillColor(rgb(0xFFFFFF, 0.12)); c.fillPath()
    c.restoreGState()
    c.addPath(shape); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(max(4, size * 0.022)); c.strokePath()
}

/// "AquaKind" in two colours with a chunky outline.
func drawWordmark(_ c: CGContext, centre p: CGPoint, size: CGFloat, alpha: CGFloat = 1) {
    let aqua = "Aqua", kind = "Kind"
    let wa = measure(aqua, size: size, width: 3000).width, wk = measure(kind, size: size, width: 3000).width
    let total = wa + wk
    let ca = P(p.x - total / 2 + wa / 2, p.y), ck = P(p.x + total / 2 - wk / 2, p.y)
    let o = size * 0.045
    for (dx, dy) in [(-o, 0), (o, 0), (0, -o), (0, o), (-o * 0.7, -o * 0.7), (o * 0.7, o * 0.7), (-o * 0.7, o * 0.7), (o * 0.7, -o * 0.7), (0, o * 2)] {
        drawLabel(c, aqua, at: P(ca.x + dx, ca.y + dy), size: size, color: rgb(C.ink), alpha: alpha)
        drawLabel(c, kind, at: P(ck.x + dx, ck.y + dy), size: size, color: rgb(C.ink), alpha: alpha)
    }
    drawLabel(c, aqua, at: ca, size: size, color: rgb(0x5FD3EA), alpha: alpha)
    drawLabel(c, kind, at: ck, size: size, color: rgb(C.coral), alpha: alpha)
}

// MARK: - A modern Indian home

func homeRoom(_ c: CGContext, t: Double, evening: Bool) {
    linear(c, [rgb(evening ? 0xF4D2B0 : 0xFDF4E8), rgb(evening ? 0xE4B48E : 0xF5E1CB)], from: P(0, 0), to: P(0, 820))
    // Window with sky and a soft beam of light
    let win = CGRect(x: 1180, y: 110, width: 560, height: 420)
    c.saveGState(); c.clip(to: win)
    if evening {
        linear(c, [rgb(0x5D6BB5), rgb(0xE59A86), rgb(0xFFD08A)], from: P(0, win.minY), to: P(0, win.maxY))
    } else {
        linear(c, [rgb(0x7EC4F0), rgb(0xCDEBFA)], from: P(0, win.minY), to: P(0, win.maxY))
    }
    for i in 0..<3 {
        let x = win.minX + (CGFloat(i) * 0.4 + CGFloat(t * 0.01)).truncatingRemainder(dividingBy: 1.2) * win.width - 60
        fillEllipse(c, CGRect(x: x, y: win.minY + 50 + CGFloat(i) * 40, width: 170, height: 50), rgb(0xFFFFFF, 0.7))
    }
    // City skyline
    for i in 0..<9 {
        let bw: CGFloat = 70, bh = 90 + rnd(i, 421) * 150
        fillRect(c, CGRect(x: win.minX + CGFloat(i) * 64, y: win.maxY - bh, width: bw, height: bh), rgb(evening ? 0x6D5A7A : 0xB8C7D6))
        if evening {
            for w in 0..<4 { fillRect(c, CGRect(x: win.minX + CGFloat(i) * 64 + 14 + CGFloat(w % 2) * 26, y: win.maxY - bh + 20 + CGFloat(w / 2) * 34, width: 14, height: 18), rgb(0xFFE08A, 0.9)) }
        }
    }
    c.restoreGState()
    c.addPath(CGPath(roundedRect: win, cornerWidth: 12, cornerHeight: 12, transform: nil)); c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(20); c.strokePath()
    c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(12); c.move(to: P(win.midX, win.minY)); c.addLine(to: P(win.midX, win.maxY)); c.strokePath()
    let beam = CGMutablePath(); beam.move(to: P(win.minX, win.maxY)); beam.addLine(to: P(win.maxX, win.maxY))
    beam.addLine(to: P(win.maxX - 200, H)); beam.addLine(to: P(win.minX - 500, H)); beam.closeSubpath()
    c.addPath(beam); c.setFillColor(rgb(evening ? 0xFFC98A : 0xFFFFFF, evening ? 0.12 : 0.18)); c.fillPath()
    // Framed picture and a shelf
    let art = CGRect(x: 520, y: 140, width: 300, height: 210)
    c.setShadow(offset: CGSize(width: 0, height: 10), blur: 20, color: rgb(0, 0.15))
    fillRect(c, art, rgb(0xFFFFFF)); c.setShadow(offset: .zero, blur: 0, color: nil)
    let inner = art.insetBy(dx: 18, dy: 18)
    linear(c, [rgb(0xBFE6F5), rgb(0xFCE3C4)], from: P(0, inner.minY), to: P(0, inner.maxY))
    c.saveGState(); c.clip(to: inner)
    let hill = CGMutablePath(); hill.move(to: P(inner.minX, inner.maxY)); hill.addLine(to: P(inner.minX + 90, inner.minY + 70))
    hill.addLine(to: P(inner.minX + 170, inner.maxY - 40)); hill.addLine(to: P(inner.minX + 220, inner.minY + 90)); hill.addLine(to: P(inner.maxX, inner.maxY)); hill.closeSubpath()
    c.addPath(hill); c.setFillColor(rgb(0x7FB3A0)); c.fillPath()
    fillEllipse(c, circle(P(inner.maxX - 50, inner.minY + 40), 22), rgb(0xFFB86B))
    c.restoreGState()
    fillRect(c, CGRect(x: 120, y: 330, width: 300, height: 14), rgb(0xC08A5B))
    emoji(c, "📚", P(190, 300), 60); emoji(c, "🪴", P(360, 290), 70)
    // Floor and rug
    linear(c, [rgb(0xD9AE84), rgb(0xC0936A)], from: P(0, 820), to: P(0, H))
    for i in 0..<10 { fillRect(c, CGRect(x: CGFloat(i) * 200, y: 820, width: 3, height: 260), rgb(0xA87B54, 0.35)) }
    fillRect(c, CGRect(x: 0, y: 812, width: W, height: 10), rgb(0xFFFFFF, 0.6))
    fillEllipse(c, CGRect(x: 280, y: 900, width: 1100, height: 160), rgb(0xE9C9A0, 0.9))
    // A big plant in the corner
    let pot = CGRect(x: 1790, y: 700, width: 110, height: 130)
    c.addPath(CGPath(roundedRect: pot, cornerWidth: 20, cornerHeight: 20, transform: nil)); c.setFillColor(rgb(0xE2A06F)); c.fillPath()
    for i in 0..<7 {
        let a = -Double.pi / 2 + (Double(i) - 3) * 0.35 + sin(t + Double(i)) * 0.04
        let tip = P(pot.midX + CGFloat(cos(a)) * 230, pot.minY + CGFloat(sin(a)) * 260)
        c.setStrokeColor(rgb(0x3E8E5A)); c.setLineWidth(6); c.move(to: P(pot.midX, pot.minY)); c.addLine(to: tip); c.strokePath()
        c.saveGState(); c.translateBy(x: tip.x, y: tip.y); c.rotate(by: CGFloat(a + .pi / 2))
        fillEllipse(c, CGRect(x: -38, y: -20, width: 76, height: 110), rgb(i % 2 == 0 ? 0x4FA36B : 0x3E8E5A))
        c.restoreGState()
    }
    if evening {
        radial(c, [rgb(0xFFE3A3, 0.45), rgb(0xFFE3A3, 0)], at: P(120, 420), radius: 520)
        fillRect(c, CGRect(x: 112, y: 440, width: 14, height: 380), rgb(0x3B3B3B))
        let shade = CGPath(roundedRect: CGRect(x: 50, y: 360, width: 140, height: 90), cornerWidth: 30, cornerHeight: 30, transform: nil)
        c.addPath(shade); c.setFillColor(rgb(0xFFF0C8)); c.fillPath()
    }
}

func sofa(_ c: CGContext, _ r: CGRect, colour: UInt32 = 0x4F8A8B) {
    c.setShadow(offset: CGSize(width: 0, height: 20), blur: 30, color: rgb(0, 0.2))
    c.addPath(CGPath(roundedRect: r, cornerWidth: 50, cornerHeight: 50, transform: nil)); c.setFillColor(rgb(colour)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    let back = CGRect(x: r.minX + 30, y: r.minY - 90, width: r.width - 60, height: 150)
    c.addPath(CGPath(roundedRect: back, cornerWidth: 50, cornerHeight: 50, transform: nil)); c.setFillColor(rgb(colour)); c.fillPath()
    c.addPath(CGPath(roundedRect: CGRect(x: r.minX + 40, y: r.minY + 10, width: r.width - 80, height: 70), cornerWidth: 30, cornerHeight: 30, transform: nil))
    c.setFillColor(rgb(0xFFFFFF, 0.12)); c.fillPath()
    fillRect(c, CGRect(x: r.minX + 30, y: r.maxY, width: 16, height: 30), rgb(0x3A2A20)); fillRect(c, CGRect(x: r.maxX - 46, y: r.maxY, width: 16, height: 30), rgb(0x3A2A20))
}

func wallClock(_ c: CGContext, at p: CGPoint, t: Double, fast: Double = 1) {
    c.setShadow(offset: CGSize(width: 0, height: 8), blur: 16, color: rgb(0, 0.2))
    fillEllipse(c, circle(p, 70), rgb(0xFFFFFF)); c.setShadow(offset: .zero, blur: 0, color: nil)
    c.setStrokeColor(rgb(0x2B2B2B)); c.setLineWidth(8); c.strokeEllipse(in: circle(p, 70))
    for i in 0..<12 {
        let a = Double(i) / 12 * 2 * .pi
        fillEllipse(c, circle(P(p.x + CGFloat(cos(a)) * 54, p.y + CGFloat(sin(a)) * 54), 4), rgb(0x2B2B2B))
    }
    let m = t * fast * 0.8, h = m / 12
    c.setLineCap(.round); c.setLineWidth(8)
    c.move(to: p); c.addLine(to: P(p.x + CGFloat(sin(h)) * 32, p.y - CGFloat(cos(h)) * 32)); c.strokePath()
    c.setLineWidth(5)
    c.move(to: p); c.addLine(to: P(p.x + CGFloat(sin(m)) * 50, p.y - CGFloat(cos(m)) * 50)); c.strokePath()
}

// MARK: - People

enum Pose { case slump, holdTablet, water, cheer, tap, phone, carry, wave }

struct Person {
    var at: CGPoint          // feet centre
    var scale: CGFloat = 1
    var shirt: UInt32 = C.sky
    var pants: UInt32 = 0x34495E
    var skin: UInt32 = 0xC98E63
    var hair: UInt32 = 0x1F1410
    var pose: Pose = .cheer
    var t: Double = 0
    var adult = false
    var smile = true
    var eyesClosed = false
    var sitting = false
    var look: CGFloat = 0     // -1 left … 1 right
    var frown = false
}

/// A child or a parent in a soft, rounded, modern style.
/// Returns the hands and the top of the head (for speech bubbles).
@discardableResult
func drawPerson(_ c: CGContext, _ p: Person) -> (left: CGPoint, right: CGPoint, head: CGPoint, top: CGPoint) {
    let s = p.scale * (p.adult ? 1.22 : 1)
    let ink = rgb(0x2A2238)
    // Ground shadow
    if !p.sitting { fillEllipse(c, CGRect(x: p.at.x - 110 * s, y: p.at.y - 16 * s, width: 220 * s, height: 34 * s), rgb(0, 0.14)) }
    c.saveGState()
    c.translateBy(x: p.at.x, y: p.at.y); c.scaleBy(x: s, y: s)
    c.setLineCap(.round); c.setLineJoin(.round)
    let breathe = CGFloat(sin(p.t * 2)) * 3
    let hip = P(0, p.sitting ? -110 : -150)
    let shoulderY = hip.y - 160 + breathe
    let head = P(0, shoulderY - 82 + (p.pose == .slump || p.pose == .phone ? 16 : 0))

    // Legs
    let legs: [(CGPoint, CGPoint)] = p.sitting
        ? [(P(-30, hip.y), P(-90, hip.y + 24)), (P(30, hip.y), P(-30, hip.y + 28))]
        : [(P(-28, hip.y), P(-34, -14)), (P(28, hip.y), P(34, -14))]
    c.setStrokeColor(rgb(p.pants)); c.setLineWidth(40)
    for (a, b) in legs { c.move(to: a); c.addLine(to: b) }
    c.strokePath()
    for (_, b) in legs { fillEllipse(c, CGRect(x: b.x - 30, y: b.y - 6, width: 60, height: 28), rgb(0xF4F4F4)) }

    // Body (a soft gradient shirt)
    let body = CGRect(x: -66, y: shoulderY, width: 132, height: hip.y - shoulderY + 24)
    c.saveGState()
    if p.adult {
        let k = CGMutablePath(); k.move(to: P(-66, shoulderY + 30)); k.addLine(to: P(-90, hip.y + 96)); k.addLine(to: P(90, hip.y + 96))
        k.addLine(to: P(66, shoulderY + 30)); k.closeSubpath()
        c.addPath(k)
    }
    c.addPath(CGPath(roundedRect: body, cornerWidth: 54, cornerHeight: 54, transform: nil))
    c.clip()
    linear(c, [rgb(p.shirt), rgb(p.shirt, 0.82)], from: P(-60, shoulderY), to: P(60, hip.y + 96))
    fillRect(c, CGRect(x: 20, y: shoulderY, width: 60, height: 400), rgb(0, 0.07))
    c.restoreGState()
    if p.adult {
        c.setStrokeColor(rgb(C.sunshine)); c.setLineWidth(20)
        c.move(to: P(-50, shoulderY + 6)); c.addQuadCurve(to: P(62, hip.y + 10), control: P(10, shoulderY + 80)); c.strokePath()
    }

    // Arms
    let wave = CGFloat(sin(p.t * 6)) * 14
    let ls = P(-56, shoulderY + 34), rs = P(56, shoulderY + 34)
    var lh: CGPoint, rh: CGPoint
    switch p.pose {
    case .slump, .phone: lh = P(-26, shoulderY + 110); rh = P(26, shoulderY + 110)
    case .holdTablet, .carry: lh = P(-46, shoulderY + 96); rh = P(46, shoulderY + 96)
    case .water: lh = P(-76, shoulderY + 150); rh = P(130, shoulderY + 40)
    case .cheer: lh = P(-120, shoulderY - 70 + wave); rh = P(120, shoulderY - 70 - wave)
    case .tap: lh = P(-70, shoulderY + 140); rh = P(76, shoulderY + 60)
    case .wave: lh = P(-70, shoulderY + 140); rh = P(110, shoulderY - 80 + wave)
    }
    c.setStrokeColor(rgb(p.shirt)); c.setLineWidth(30)
    for (a, b) in [(ls, lh), (rs, rh)] { c.move(to: a); c.addLine(to: b) }
    c.strokePath()
    for h in [lh, rh] { fillEllipse(c, circle(h, 16), rgb(p.skin)) }

    // Head: neck, ears, face, hair
    fillRect(c, CGRect(x: -16, y: head.y + 50, width: 32, height: 36), rgb(p.skin, 0.95))
    let hr: CGFloat = 70
    fillEllipse(c, circle(P(head.x - hr + 2, head.y + 8), 15), rgb(p.skin))
    fillEllipse(c, circle(P(head.x + hr - 2, head.y + 8), 15), rgb(p.skin))
    c.saveGState()
    c.addEllipse(in: CGRect(x: head.x - hr, y: head.y - hr, width: hr * 2, height: hr * 2.05)); c.clip()
    radial(c, [rgb(p.skin), rgb(p.skin)], at: head, radius: hr * 1.2)
    fillEllipse(c, CGRect(x: head.x + 10, y: head.y - hr, width: hr * 1.6, height: hr * 2.4), rgb(0, 0.05))
    c.restoreGState()
    let hairPath = CGMutablePath()
    hairPath.addArc(center: P(head.x, head.y + 4), radius: hr + 6, startAngle: .pi * 1.02, endAngle: .pi * 1.98, clockwise: false)
    hairPath.addQuadCurve(to: P(head.x + 6, head.y - hr * 0.42), control: P(head.x + 50, head.y - hr * 0.15))
    hairPath.addQuadCurve(to: P(head.x - hr - 4, head.y + 2), control: P(head.x - 46, head.y - hr * 0.2))
    hairPath.closeSubpath()
    c.addPath(hairPath); c.setFillColor(rgb(p.hair)); c.fillPath()
    fillEllipse(c, CGRect(x: head.x - 30, y: head.y - hr - 2, width: 50, height: 16), rgb(0xFFFFFF, 0.12))
    if p.adult {
        fillEllipse(c, circle(P(head.x - hr * 0.72, head.y - hr * 0.78), 32), rgb(p.hair))
        fillEllipse(c, circle(P(0, head.y - 22), 5), rgb(C.blush))
    }
    // Face
    let ex = p.look * 9
    if p.eyesClosed {
        c.setStrokeColor(ink); c.setLineWidth(5)
        for x in [-25.0, 25.0] { c.move(to: P(CGFloat(x) - 11 + ex, head.y + 6)); c.addQuadCurve(to: P(CGFloat(x) + 11 + ex, head.y + 6), control: P(CGFloat(x) + ex, head.y + 14)) }
        c.strokePath()
    } else {
        for x in [-25.0, 25.0] {
            fillEllipse(c, CGRect(x: CGFloat(x) - 9 + ex, y: head.y - 8, width: 18, height: 22), ink)
            fillEllipse(c, circle(P(CGFloat(x) - 3 + ex, head.y - 2), 4), rgb(0xFFFFFF))
        }
    }
    c.setStrokeColor(ink); c.setLineWidth(4)
    for x in [-25.0, 25.0] {
        let tilt: CGFloat = p.frown ? (x < 0 ? 5 : -5) : 0
        c.move(to: P(CGFloat(x) - 12 + ex, head.y - 24 + tilt)); c.addLine(to: P(CGFloat(x) + 12 + ex, head.y - 24 - tilt))
    }
    c.strokePath()
    fillEllipse(c, circle(P(-42 + ex, head.y + 22), 12), rgb(C.blush, 0.3))
    fillEllipse(c, circle(P(42 + ex, head.y + 22), 12), rgb(C.blush, 0.3))
    c.setLineWidth(5)
    if p.smile {
        c.move(to: P(-16 + ex, head.y + 30)); c.addQuadCurve(to: P(16 + ex, head.y + 30), control: P(ex, head.y + 46))
    } else {
        c.move(to: P(-12 + ex, head.y + 38)); c.addQuadCurve(to: P(12 + ex, head.y + 38), control: P(ex, head.y + 33))
    }
    c.strokePath()
    c.restoreGState()
    func world(_ q: CGPoint) -> CGPoint { P(p.at.x + q.x * s, p.at.y + q.y * s) }
    return (world(lh), world(rh), world(head), world(P(head.x, head.y - hr - 10)))
}

/// A tablet or phone with something on its screen.
func drawTablet(_ c: CGContext, centre p: CGPoint, width w: CGFloat, ratio: CGFloat = 0.72, glow: Bool = false, screen: (CGContext, CGRect) -> Void) {
    let h = w * ratio
    let r = CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h)
    if glow { radial(c, [rgb(0x9FE6FF, 0.45), rgb(0x9FE6FF, 0)], at: p, radius: max(w, h) * 1.2) }
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: w * 0.04), blur: w * 0.08, color: rgb(0, 0.3))
    c.addPath(CGPath(roundedRect: r, cornerWidth: w * 0.07, cornerHeight: w * 0.07, transform: nil)); c.setFillColor(rgb(0x1C1F26)); c.fillPath()
    c.restoreGState()
    let sr = r.insetBy(dx: w * 0.04, dy: w * 0.04)
    c.saveGState()
    c.addPath(CGPath(roundedRect: sr, cornerWidth: w * 0.035, cornerHeight: w * 0.035, transform: nil)); c.clip()
    screen(c, sr)
    let gl = CGMutablePath(); gl.move(to: P(sr.minX, sr.minY)); gl.addLine(to: P(sr.minX + sr.width * 0.45, sr.minY))
    gl.addLine(to: P(sr.minX, sr.minY + sr.height * 0.6)); gl.closeSubpath()
    c.addPath(gl); c.setFillColor(rgb(0xFFFFFF, 0.07)); c.fillPath()
    c.restoreGState()
}

/// A tiny tank on a screen: water, sand and Bubbles.
func miniTank(_ c: CGContext, _ r: CGRect, t: Double, happy: Bool = true, extra: ((CGContext, CGRect) -> Void)? = nil) {
    linear(c, [rgb(C.waterTop), rgb(C.waterDeep)], from: P(0, r.minY), to: P(0, r.maxY))
    fillRect(c, CGRect(x: r.minX, y: r.maxY - r.height * 0.18, width: r.width, height: r.height * 0.18), rgb(C.sand))
    weed(c, base: P(r.minX + r.width * 0.12, r.maxY - r.height * 0.1), height: r.height * 0.5, t: t, color: C.leaf, width: r.width * 0.03)
    weed(c, base: P(r.maxX - r.width * 0.1, r.maxY - r.height * 0.1), height: r.height * 0.38, t: t + 1, color: C.leafDark, width: r.width * 0.03)
    risingBubbles(c, in: r, t: t, count: 5, seed: 7, alpha: 0.6)
    drawBigFish(c, FishLook(at: P(r.midX + CGFloat(sin(t)) * r.width * 0.15, r.midY + CGFloat(sin(t * 1.8)) * 6),
                            scale: r.width / 520, left: cos(t) < 0, time: t, paint: .classic, mood: happy ? .giggle : .normal))
    extra?(c, r)
}

/// A social feed scrolling on a phone.
func feedScreen(_ c: CGContext, _ r: CGRect, t: Double) {
    fillRect(c, r, rgb(0x16181F))
    let colors: [UInt32] = [C.coral, C.violet, C.sky, C.hotPink, C.sunshine, C.mint]
    let cardH = r.width * 0.9
    let off = CGFloat(t * 140).truncatingRemainder(dividingBy: cardH + 20)
    for i in -1..<4 {
        let y = r.minY + CGFloat(i) * (cardH + 20) - off + 20
        let card = CGRect(x: r.minX + 12, y: y, width: r.width - 24, height: cardH)
        let idx = (i + Int(t * 140 / Double(cardH + 20)) + 10) % colors.count
        c.addPath(CGPath(roundedRect: card, cornerWidth: 14, cornerHeight: 14, transform: nil))
        c.saveGState(); c.clip()
        linear(c, [rgb(colors[idx]), rgb(colors[(idx + 2) % colors.count])], from: P(card.minX, card.minY), to: P(card.maxX, card.maxY))
        c.restoreGState()
        drawLabel(c, ["▶︎", "♥︎", "★", "▶︎", "♥︎", "★"][idx], at: P(card.midX, card.midY), size: card.width * 0.3, color: rgb(0xFFFFFF, 0.85))
    }
}

func sourceNote(_ c: CGContext, _ text: String, in r: CGRect, alpha: CGFloat = 1) {
    c.saveGState(); c.setAlpha(alpha)
    drawText(c, text, in: r, size: 24, color: rgb(0x52606D), weight: .medium)
    c.restoreGState()
}

func kidIcon(_ c: CGContext, _ p: CGPoint, _ size: CGFloat, _ colour: CGColor) {
    fillEllipse(c, circle(P(p.x, p.y - size * 0.3), size * 0.2), colour)
    let body = CGPath(roundedRect: CGRect(x: p.x - size * 0.24, y: p.y - size * 0.06, width: size * 0.48, height: size * 0.46),
                      cornerWidth: size * 0.2, cornerHeight: size * 0.2, transform: nil)
    c.addPath(body); c.setFillColor(colour); c.fillPath()
}

func house(_ c: CGContext, at p: CGPoint, size s: CGFloat, lit: Double, colour: UInt32) {
    let body = CGRect(x: p.x - s * 0.4, y: p.y - s * 0.35, width: s * 0.8, height: s * 0.6)
    c.setShadow(offset: CGSize(width: 0, height: 8), blur: 18, color: rgb(0, 0.25))
    c.addPath(CGPath(roundedRect: body, cornerWidth: 8, cornerHeight: 8, transform: nil)); c.setFillColor(rgb(colour)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    let roof = CGMutablePath(); roof.move(to: P(p.x - s * 0.5, p.y - s * 0.32)); roof.addLine(to: P(p.x, p.y - s * 0.72)); roof.addLine(to: P(p.x + s * 0.5, p.y - s * 0.32)); roof.closeSubpath()
    c.addPath(roof); c.setFillColor(rgb(0xB5533C)); c.fillPath()
    let win = CGRect(x: p.x - s * 0.14, y: p.y - s * 0.2, width: s * 0.28, height: s * 0.24)
    if lit > 0 { radial(c, [rgb(0xFFE08A, 0.6 * CGFloat(lit)), rgb(0xFFE08A, 0)], at: P(win.midX, win.midY), radius: s * 0.6) }
    fillRect(c, win, lit > 0.5 ? rgb(0xFFE08A) : rgb(0x3A3F55))
}

// MARK: - The film

func buildFilm() -> [Page] {
    var pages: [Page] = []
    let aarav = Person(at: P(0, 0), shirt: C.coral, pants: 0x3D5A80, skin: 0xC68B5E)
    let mother = Person(at: P(0, 0), shirt: 0x2A9D8F, skin: 0xB97F55, adult: true)
    let night: [UInt32] = [0x5B4B9A, 0xE07A5F, 0x3D5A80, 0xF2A65A]
    let calm: [UInt32] = [0x8EDBEA, 0xB8E0D2, 0xFFD6A5, 0xCDB4DB]

    // 1. A scene every parent knows
    pages.append(Page(lines: [MO("Aarav! Beta, come and help me set the table."), KID("Five more minutes, Mumma!"),
                              MO("You said that an hour ago…")], music: .night,
                      sfx: [Sfx(name: "sfx_glass", at: .lineStart(0, 0.2), volume: 0.35)], lead: 1.2, tail: 1.0) { c, k, s in
        homeRoom(c, t: k.t, evening: true)
        wallClock(c, at: P(960, 220), t: k.t, fast: 3)
        sofa(c, CGRect(x: 260, y: 640, width: 640, height: 180))
        var kid = aarav; kid.at = P(560, 820); kid.sitting = true; kid.pose = .phone; kid.t = k.t; kid.smile = !k.speaking(1); kid.scale = 0.95
        let kh = drawPerson(c, kid)
        drawTablet(c, centre: P(kh.left.x / 2 + kh.right.x / 2, kh.left.y - 30), width: 70, ratio: 1.8, glow: true) { c, r in feedScreen(c, r, t: k.t) }
        s.anchors["KID"] = kh.top
        // Kitchen counter
        let counter = CGRect(x: 1260, y: 640, width: 700, height: 190)
        c.setShadow(offset: CGSize(width: 0, height: 14), blur: 24, color: rgb(0, 0.2))
        fillRect(c, counter, rgb(0xF2EEE8)); c.setShadow(offset: .zero, blur: 0, color: nil)
        fillRect(c, CGRect(x: 1260, y: 630, width: 700, height: 20), rgb(0x9C8C7C))
        emoji(c, "🍽️", P(1700, 600), 80); emoji(c, "🥘", P(1840, 596), 80)
        var m = mother; m.at = P(1450, 1010); m.pose = .carry; m.t = k.t; m.look = -1; m.smile = false; m.frown = k.t > k.ls(2)
        let mh = drawPerson(c, m)
        emoji(c, "🍽️", P(mh.left.x / 2 + mh.right.x / 2, mh.left.y - 10), 90)
        s.anchors["MO"] = mh.top
        bokeh(c, t: k.t, count: 10)
    })

    // 2. Talking to parents
    pages.append(Page(lines: [N("Dear parents… does this sound familiar?"), N("You ask. They promise. And the job waits.")], music: .night,
                      subtitles: false, lead: 0.8) { c, k, _ in
        meshBackground(c, t: k.t, palette: night, base: 0x1E1B3A)
        kinetic(c, t: k.t, lines: [("Dear parents,", k.ls(0)), ("does this sound familiar?", k.ls(0) + 1.0)], centreY: 300, size: 70)
        kinetic(c, t: k.t, lines: [("You ask.", k.ls(1)), ("They promise.", k.ls(1) + 0.8), ("The job waits.", k.ls(1) + 1.7)],
                centreY: 700, size: 92, accent: 2)
        bokeh(c, t: k.t, count: 16)
    })

    pages.append(Page(lines: [N("If it does, here is something we want you to know."), N("It's not just you.")], music: .night,
                      subtitles: false, lead: 0.6, tail: 1.6) { c, k, _ in
        meshBackground(c, t: k.t, palette: night, base: 0x1E1B3A)
        kinetic(c, t: k.t, lines: [("Here's something we want you to know.", k.ls(0))], centreY: 380, size: 54)
        kinetic(c, t: k.t, lines: [("It's not just you.", k.ls(1))], centreY: 560, size: 130, color: C.sunshine)
        bokeh(c, t: k.t, count: 16)
    })

    // 3. The research: India's Time Use Survey
    pages.append(Page(lines: [N("India's Time Use Survey of 2024 asked more than four and a half lakh people how they spend their day."),
                              N("Among children aged six to fourteen, only about twelve in a hundred did any household work. Around ten minutes a day.")],
                      music: .night, lead: 0.8) { c, k, _ in
        meshBackground(c, t: k.t, palette: calm, base: 0xEAF4F8)
        c.saveGState()
        let card = CGRect(x: 180, y: 80, width: 1560, height: 760)
        glassCard(c, card, pop: step(k.t, 0, 0.6))
        drawLabel(c, "Out of 100 children aged 6–14…", at: P(card.minX + 460, card.minY + 80), size: 42)
        let lit = step(k.t, k.ls(1), k.ls(1) + 2.0)
        for i in 0..<100 {
            let p = P(card.minX + 100 + CGFloat(i % 10) * 76, card.minY + 165 + CGFloat(i / 10) * 52)
            kidIcon(c, p, 40, i < Int((12 * lit).rounded()) ? rgb(C.coral) : rgb(0xC9D3DD))
        }
        drawLabel(c, String(format: "%.1f%%", 11.7 * lit), at: P(card.minX + 1180, card.minY + 290), size: 170, color: rgb(C.coral))
        drawText(c, "did any household work on the survey day", in: CGRect(x: card.minX + 900, y: card.minY + 390, width: 560, height: 120), size: 40, color: rgb(C.ink))
        chip(c, "≈ 10 minutes a day", at: P(card.minX + 1180, card.minY + 560), size: 38, fill: C.lemon, alpha: CGFloat(step(k.t, k.ls(1) + 2.2, k.ls(1) + 2.8)))
        sourceNote(c, "Source: MoSPI, Time Use Survey 2024 (4,54,192 people). The survey records activities of 10 minutes or more.",
                   in: CGRect(x: card.minX + 60, y: card.maxY - 66, width: card.width - 120, height: 60))
        c.restoreGState()
    })

    pages.append(Page(lines: [N("And it isn't shared fairly. Girls do household work more than three times as often as boys."),
                              N("UNICEF says boys should share it equally.")], music: .night) { c, k, _ in
        meshBackground(c, t: k.t, palette: calm, base: 0xEAF4F8)
        c.saveGState()
        let card = CGRect(x: 260, y: 110, width: 1400, height: 700)
        glassCard(c, card, pop: step(k.t, 0, 0.6))
        drawLabel(c, "Children aged 6–14 doing household work", at: P(960, card.minY + 80), size: 44)
        let g = step(k.t, 0.8, 2.6)
        for (i, row) in [("Girls", 22.5, C.pink), ("Boys", 6.5, C.sky)].enumerated() {
            let y = card.minY + 230 + CGFloat(i) * 190
            drawLabel(c, row.0, at: P(card.minX + 170, y + 50), size: 48)
            let track = CGRect(x: card.minX + 330, y: y, width: 900, height: 100)
            c.addPath(CGPath(roundedRect: track, cornerWidth: 50, cornerHeight: 50, transform: nil)); c.setFillColor(rgb(0xEEF2F6)); c.fillPath()
            let bar = CGRect(x: track.minX, y: y, width: max(100, 900 * CGFloat(row.1 / 25 * g)), height: 100)
            c.addPath(CGPath(roundedRect: bar, cornerWidth: 50, cornerHeight: 50, transform: nil)); c.setFillColor(rgb(row.2)); c.fillPath()
            drawLabel(c, String(format: "%.1f%%", row.1 * g), at: P(bar.maxX - 90, y + 50), size: 44, color: rgb(0xFFFFFF))
        }
        sourceNote(c, "Source: UNICEF Innocenti 2024, children's unpaid domestic work in India (Time Use Survey 2019 data).",
                   in: CGRect(x: card.minX + 60, y: card.maxY - 66, width: card.width - 120, height: 60))
        c.restoreGState()
    })

    // 4. Don't blame yourself
    pages.append(Page(lines: [N("So please, don't blame yourself. This is happening in homes all over India."),
                              N("And that's exactly why we are here.")], music: .morning,
                      sfx: [Sfx(name: "sfx_sparkle", at: .lineStart(1, 0.2), volume: 0.4)]) { c, k, _ in
        meshBackground(c, t: k.t, palette: night, base: 0x221D44)
        let colours: [UInt32] = [0xF2E8CF, 0xE9D8C4, 0xF6DCC2, 0xE5E5EA]
        for i in 0..<21 {
            let p = P(220 + CGFloat(i % 7) * 246, 290 + CGFloat(i / 7) * 200 + CGFloat(i % 2) * 26)
            let lit = step(k.t, 0.6 + Double(rnd(i, 431)) * 3.0, 0.9 + Double(rnd(i, 431)) * 3.0)
            house(c, at: p, size: 150, lit: lit, colour: colours[i % 4])
        }
        chip(c, "You're not alone 💛", at: P(960, 120), size: 50, alpha: CGFloat(step(k.t, 0.4, 1.0)))
        chip(c, "We're here to help", at: P(960, 850), size: 46, fill: C.sunshine, alpha: CGFloat(step(k.t, k.ls(1), k.ls(1) + 0.5)))
        bokeh(c, t: k.t, count: 12)
    })

    // 5. Screen time
    pages.append(Page(lines: [N("Here is one more thing every parent knows. Children don't want to put the screen down."),
                              N("Almost half of urban parents of nine to thirteen year olds say their child spends three hours or more a day on social media, videos and games.")],
                      music: .night) { c, k, _ in
        meshBackground(c, t: k.t, palette: [0x3D5A80, 0x98C1D9, 0xE0FBFC, 0xEE6C4D], base: 0x1B2A41)
        drawTablet(c, centre: P(480, 520), width: 330, ratio: 2.0, glow: true) { c, r in feedScreen(c, r, t: k.t) }
        c.saveGState()
        let card = CGRect(x: 820, y: 170, width: 940, height: 640)
        glassCard(c, card, pop: step(k.t, k.ls(1) - 0.3, k.ls(1) + 0.3))
        let g = step(k.t, k.ls(1), k.ls(1) + 2)
        drawLabel(c, "\(Int((49 * g).rounded()))%", at: P(card.midX, card.minY + 150), size: 170, color: rgb(C.coral))
        drawText(c, "of urban parents of 9–13-year-olds say their child spends 3+ hours a day on social media, videos and games",
                 in: CGRect(x: card.minX + 70, y: card.minY + 250, width: card.width - 140, height: 160), size: 36, color: rgb(C.ink))
        for h in 0..<3 {
            let on = step(k.t, k.ls(1) + 2.0 + Double(h) * 0.5, k.ls(1) + 2.4 + Double(h) * 0.5)
            let p = P(card.midX - 200 + CGFloat(h) * 200, card.minY + 470)
            fillEllipse(c, circle(p, 60), rgb(on > 0.5 ? C.sunshine : 0xEEF2F6))
            drawLabel(c, "\(h + 1)h", at: p, size: 40, color: rgb(C.ink))
        }
        sourceNote(c, "Source: LocalCircles national survey, Dec 2022 (9,633 responses). Parent-reported, urban India.",
                   in: CGRect(x: card.minX + 50, y: card.maxY - 76, width: card.width - 100, height: 70))
        c.restoreGState()
        if k.t < k.ls(1) {
            chip(c, "Screens: always on 📱", at: P(1290, 480), size: 54, alpha: CGFloat(step(k.t, 0.5, 1.0) * (1 - step(k.t, k.ls(1) - 0.4, k.ls(1)))))
        }
    })

    // 6. The flip
    pages.append(Page(lines: [N("So we asked ourselves: what if that screen time… became the reason they help at home?")], music: .morning,
                      sfx: [Sfx(name: "sfx_whoosh", at: .page(2.4)), Sfx(name: "sfx_sparkle", at: .page(3.2))], tail: 2.2) { c, k, _ in
        meshBackground(c, t: k.t, palette: [0x8EDBEA, 0xFFD6A5, 0xB8E0D2, 0xFDFFB6], base: 0xF4FBFD)
        let flip = step(k.t, 2.2, 3.2)
        drawTablet(c, centre: P(960, 500), width: 330, ratio: 2.0, glow: flip > 0.5) { c, r in
            feedScreen(c, r, t: k.t)
            if flip > 0 {
                c.saveGState(); c.setAlpha(CGFloat(flip)); c.beginTransparencyLayer(auxiliaryInfo: nil)
                miniTank(c, r, t: k.t)
                c.endTransparencyLayer(); c.restoreGState()
            }
        }
        for (i, job) in ["🪴 Water the plants", "🛏️ Make the bed", "🍽️ Set the table"].enumerated() {
            let go = easeOutBack(step(k.t, 3.4 + Double(i) * 0.35, 4.1 + Double(i) * 0.35))
            let target = [P(420, 330), P(1500, 330), P(1500, 690)][i]
            chip(c, job, at: lerp(P(960, 500), target, go), size: 40, alpha: CGFloat(min(1, go * 2)))
        }
        let end = step(k.t, k.le(0) + 0.2, k.le(0) + 0.8)
        if end > 0 {
            chip(c, "Screen time → Helping time", at: P(960, 950), size: 56, fill: C.ink, ink: 0xFFFFFF, alpha: CGFloat(end))
        }
        sparkleBurst(c, at: P(960, 500), t: k.t, start: 3.2, radius: 380)
    })

    // 7. Meet AquaKind
    pages.append(Page(lines: [N("Meet AquaKind. An iPad game where your child paints their own fish… and that fish depends on them.")],
                      music: .morning, sfx: [Sfx(name: "sfx_sparkle", at: .page(0.5)), Sfx(name: "sfx_yay", at: .page(1.4), volume: 0.4)],
                      lead: 1.0) { c, k, _ in
        titleBackground(c, t: k.t)
        let pop = easeOutBack(step(k.t, 0.3, 1.1))
        c.saveGState()
        c.translateBy(x: 960, y: 380); c.scaleBy(x: CGFloat(pop), y: CGFloat(pop)); c.translateBy(x: -960, y: -380)
        drawLogoIcon(c, centre: P(960, 380), size: 320, t: k.t)
        c.restoreGState()
        drawWordmark(c, centre: P(960, 650), size: 130, alpha: CGFloat(step(k.t, 0.8, 1.4)))
        chip(c, "Turn screen time into helping time 💛", at: P(960, 800), size: 42, alpha: CGFloat(step(k.t, 1.4, 2.0)))
        bokeh(c, t: k.t, count: 10, warm: false)
    })

    // 8. The daily loop
    let steps = [("🍽️", "Feed at breakfast and dinner"), ("🧽", "Keep the water clean"), ("🏠", "One real job at home"), ("⭐️", "A Good Day!")]
    pages.append(Page(lines: [N("Every day is simple. Feed the fish at breakfast and dinner, and keep its water clean."),
                              N("Then the fish asks for one real job at home. Do it, and it's a Good Day.")],
                      music: .morning, sfx: [Sfx(name: "sfx_bubble", at: .lineStart(0, 1.2)), Sfx(name: "sfx_bubble", at: .lineStart(0, 3.4)),
                                             Sfx(name: "sfx_bubble", at: .lineStart(1, 0.5)), Sfx(name: "sfx_yay", at: .lineEnd(1, -0.4), volume: 0.4)]) { c, k, _ in
        meshBackground(c, t: k.t, palette: calm, base: 0xEAF4F8)
        let ctr = P(960, 500), rad: CGFloat = 300
        let times = [k.ls(0) + 1.2, k.ls(0) + 3.4, k.ls(1) + 0.5, k.le(1) - 0.4]
        c.setStrokeColor(rgb(C.waterDeep, 0.6)); c.setLineWidth(10); c.setLineDash(phase: CGFloat(-k.t * 40), lengths: [24, 20])
        c.strokeEllipse(in: circle(ctr, rad)); c.setLineDash(phase: 0, lengths: [])
        drawBigFish(c, FishLook(at: ctr, scale: 0.8, time: k.t, paint: .classic, mood: k.t > times[3] ? .giggle : .normal))
        for (i, st) in steps.enumerated() {
            let a = -Double.pi / 2 + Double(i) * .pi / 2
            let p = P(ctr.x + CGFloat(cos(a)) * rad * 1.5, ctr.y + CGFloat(sin(a)) * rad * 1.08)
            c.saveGState()
            let r = CGRect(x: p.x - 240, y: p.y - 70, width: 480, height: 140)
            glassCard(c, r, pop: step(k.t, times[i] - 0.2, times[i] + 0.3), fill: i == 3 ? C.sunshine : 0xFFFFFF)
            emoji(c, st.0, P(r.minX + 72, r.midY), 70)
            drawText(c, st.1, in: CGRect(x: r.minX + 135, y: r.minY + 24, width: r.width - 155, height: 100), size: 36, color: rgb(C.ink), align: .left)
            c.restoreGState()
        }
        sparkleBurst(c, at: ctr, t: k.t, start: times[3], radius: 300)
    })

    // 9. A day with Aarav
    pages.append(Page(lines: [N("Meet Aarav. He's nine. Every morning before school, he feeds Bubbles, the fish he painted himself."),
                              KID("Good morning, Bubbles!"), B("Good morning, Aarav! Breakfast time!")],
                      music: .morning, sfx: [Sfx(name: "sfx_chomp", at: .lineStart(2, 1.2)), Sfx(name: "sfx_chomp", at: .lineStart(2, 1.8))]) { c, k, s in
        homeRoom(c, t: k.t, evening: false)
        emoji(c, "🎒", P(250, 880), 120)
        var kid = aarav; kid.at = P(780, 1000); kid.pose = k.speaking(1) ? .wave : .holdTablet; kid.t = k.t; kid.look = 0.5
        let kh = drawPerson(c, kid)
        s.anchors["KID"] = kh.top
        drawTablet(c, centre: P(1300, 560), width: 560) { c, r in
            miniTank(c, r, t: k.t) { c, r in
                let st = k.ls(2) + 0.8
                for i in 0..<5 {
                    let y = r.minY + 20 + CGFloat(max(0, k.t - st - Double(i) * 0.25)) * 160
                    if k.t > st && y < r.midY { pebble(c, P(r.midX - 30 + CGFloat(i % 3) * 30, y), 7, 0xB07A4A) }
                }
            }
        }
        s.anchors["B"] = P(1300, 400)
        chip(c, "7:30 am · Breakfast 🍽️", at: P(1300, 200), size: 36, alpha: CGFloat(step(k.t, 0.5, 1.0)))
        bokeh(c, t: k.t, count: 8)
    })

    pages.append(Page(lines: [B("Aarav, can you water the plants today?"), KID("On it!"),
                              N("Each day, Bubbles asks for one small, real job at home. Chores only, never homework.")],
                      music: .morning, sfx: [Sfx(name: "sfx_bubble", at: .lineStart(0, 0))]) { c, k, s in
        paintedSky(c, CGRect(x: 0, y: 0, width: W, height: 700), t: k.t, evening: false)
        fillRect(c, CGRect(x: 0, y: 700, width: W, height: 380), rgb(0xE3C9A8))
        c.setShadow(offset: CGSize(width: 0, height: 10), blur: 20, color: rgb(0, 0.15))
        fillRect(c, CGRect(x: 0, y: 560, width: W, height: 18), rgb(0xFFFFFF))
        c.setShadow(offset: .zero, blur: 0, color: nil)
        for i in 0..<20 { fillRect(c, CGRect(x: CGFloat(i) * 100 + 30, y: 575, width: 8, height: 130), rgb(0xFFFFFF, 0.9)) }
        let watering = k.t > k.le(1)
        for (i, x) in [1180.0, 1390.0, 1600.0].enumerated() {
            let grow = CGFloat(step(k.t, k.le(1) + Double(i) * 0.6, k.le(1) + 1.5 + Double(i) * 0.6))
            let pot = CGRect(x: CGFloat(x) - 65, y: 760, width: 130, height: 120)
            c.setShadow(offset: CGSize(width: 0, height: 10), blur: 16, color: rgb(0, 0.2))
            c.addPath(CGPath(roundedRect: pot, cornerWidth: 18, cornerHeight: 18, transform: nil)); c.setFillColor(rgb(0xE07A5F)); c.fillPath()
            c.setShadow(offset: .zero, blur: 0, color: nil)
            for j in 0..<3 { weed(c, base: P(CGFloat(x) - 30 + CGFloat(j) * 30, 765), height: 90 + 50 * grow + CGFloat(j % 2) * 20, t: k.t + Double(j), color: C.leaf, width: 14) }
            emoji(c, "🌼", P(CGFloat(x), 640 - 50 * grow), 60 * (0.5 + 0.5 * grow))
        }
        var kid = aarav; kid.at = P(800, 1000); kid.pose = watering ? .water : .holdTablet; kid.t = k.t; kid.look = 1
        let h = drawPerson(c, kid)
        s.anchors["KID"] = h.top
        if watering {
            emoji(c, "🚿", P(h.right.x + 40, h.right.y - 10), 110, rotation: 0.3)
            for i in 0..<10 {
                let f = (k.t * 1.5 + Double(i) * 0.1).truncatingRemainder(dividingBy: 1)
                let target = 1180 + 210 * CGFloat(Int(k.t / 1.5) % 3)
                fillEllipse(c, circle(lerp(P(h.right.x + 90, h.right.y), P(target, 760), f), 7), rgb(0x7CC8FF, CGFloat(1 - f)))
            }
        } else {
            drawTablet(c, centre: P(h.left.x / 2 + h.right.x / 2, h.left.y - 40), width: 200) { c, r in miniTank(c, r, t: k.t) }
            s.anchors["B"] = P(h.left.x / 2 + h.right.x / 2, h.left.y - 110)
        }
        c.saveGState()
        let card = CGRect(x: 80, y: 80, width: 620, height: 270)
        glassCard(c, card, pop: step(k.t, 0.3, 0.9))
        drawLabel(c, "Today's home job", at: P(card.midX, card.minY + 56), size: 34, color: rgb(0x52606D))
        drawText(c, "🪴 Water the plants", in: CGRect(x: card.minX + 20, y: card.minY + 100, width: card.width - 40, height: 70), size: 52, color: rgb(C.ink))
        chip(c, "Chores only, never homework", at: P(card.midX, card.maxY - 46), size: 26, fill: C.mint)
        c.restoreGState()
    })

    pages.append(Page(lines: [MO("Well done, beta! I'm so proud of you."),
                              N("Mum checks it and confirms with one tap. No coins for chores. Just real praise.")],
                      music: .morning, sfx: [Sfx(name: "sfx_glass", at: .page(0.6)), Sfx(name: "sfx_yay", at: .page(1.0), volume: 0.4)]) { c, k, s in
        homeRoom(c, t: k.t, evening: false)
        var m = mother; m.at = P(640, 1000); m.pose = .tap; m.t = k.t; m.look = 1
        let mh = drawPerson(c, m)
        s.anchors["MO"] = mh.top
        drawTablet(c, centre: P(mh.right.x + 170, mh.right.y - 30), width: 320) { c, r in
            fillRect(c, r, rgb(0xF7F9FB))
            drawText(c, "Aarav · Water the plants 🪴", in: CGRect(x: r.minX + 10, y: r.minY + 22, width: r.width - 20, height: 60), size: 22, color: rgb(C.ink))
            let done = k.t > 0.6
            let b = CGRect(x: r.midX - 85, y: r.maxY - 90, width: 170, height: 60)
            c.addPath(CGPath(roundedRect: b, cornerWidth: 30, cornerHeight: 30, transform: nil)); c.setFillColor(rgb(done ? C.leaf : C.sunshine)); c.fillPath()
            drawLabel(c, done ? "✓ Done" : "Confirm", at: P(b.midX, b.midY), size: 26, color: rgb(done ? 0xFFFFFF : C.ink))
        }
        var kid = aarav; kid.at = P(1400, 1000); kid.pose = .cheer; kid.t = k.t; kid.look = -1
        let kh = drawPerson(c, kid)
        hearts(c, from: kh.head, t: k.t, start: 0.8, count: 10, symbol: "💛")
    })

    pages.append(Page(lines: [N("Fish fed, water clean, job done. That's a Good Day! And every Good Day unlocks more of the story."),
                              B("Yay! A Good Day!")],
                      music: .morning, sfx: [Sfx(name: "sfx_sparkle", at: .page(2.6)), Sfx(name: "sfx_yay", at: .lineStart(1, 0), volume: 0.45)]) { c, k, s in
        homeRoom(c, t: k.t, evening: true)
        var kid = aarav; kid.at = P(620, 1000); kid.pose = .cheer; kid.t = k.t; kid.look = 1
        drawPerson(c, kid)
        drawTablet(c, centre: P(1250, 540), width: 660) { c, r in
            miniTank(c, r, t: k.t) { c, r in
                let pop = step(k.t, 2.4, 3.0)
                if pop > 0 {
                    fillRect(c, r, rgb(C.ink, 0.25 * CGFloat(pop)))
                    chip(c, "⭐️ Good Day!", at: P(r.midX, r.midY - 50), size: 60 * CGFloat(0.6 + 0.4 * easeOutBack(pop)), fill: C.sunshine)
                    chip(c, "Next chapter unlocked 📖", at: P(r.midX, r.midY + 70), size: 32, alpha: CGFloat(step(k.t, 3.4, 3.9)))
                }
            }
        }
        s.anchors["B"] = P(1250, 330)
        sparkleBurst(c, at: P(1250, 500), t: k.t, start: 2.6, radius: 380, count: 18)
        bokeh(c, t: k.t, count: 10)
    })

    // 10. Inside the game
    let featuresA = [("🎨", "Aqua Art", "Paint your own fish"), ("🍽️", "Meal times", "Breakfast and dinner"),
                     ("🧽", "Clean tank", "Wipe the glass, change water"), ("🎾", "Tricks", "Teach roll, jump and more")]
    let featuresB = [("💬", "Fish chat", "They talk as a group"), ("📸", "Photo booth", "Pose with your fish"),
                     ("🪄", "In my room", "See the tank with AR"), ("📖", "8 chapters", "A story that grows")]
    for (n, set) in [featuresA, featuresB].enumerated() {
        let line = n == 0
            ? N("Inside AquaKind, children paint their own fish, feed it at meal times, keep its tank clean, and teach it tricks.")
            : N("The fish chat together, pose for photos, and can even swim into your room with AR. And the story keeps growing, chapter by chapter.")
        pages.append(Page(lines: [line], music: .play,
                          sfx: (0..<4).map { Sfx(name: "sfx_bubble", at: .lineStart(0, 0.3 + Double($0) * 1.4), volume: 0.4) }) { c, k, _ in
            meshBackground(c, t: k.t, palette: calm, base: 0xEAF4F8)
            for (i, f) in set.enumerated() {
                let r = CGRect(x: 230 + CGFloat(i % 2) * 760, y: 90 + CGFloat(i / 2) * 400, width: 700, height: 340)
                c.saveGState()
                glassCard(c, r, pop: step(k.t, k.ls(0) + 0.2 + Double(i) * 1.4, k.ls(0) + 0.7 + Double(i) * 1.4))
                let shot = CGRect(x: r.minX + 30, y: r.minY + 30, width: 280, height: 280)
                c.saveGState()
                c.addPath(CGPath(roundedRect: shot, cornerWidth: 26, cornerHeight: 26, transform: nil)); c.clip()
                miniTank(c, shot, t: k.t + Double(i))
                c.restoreGState()
                emoji(c, f.0, P(shot.maxX - 50, shot.minY + 50), 70)
                drawText(c, f.1, in: CGRect(x: r.minX + 340, y: r.minY + 80, width: 330, height: 70), size: 50, color: rgb(C.ink), align: .left)
                drawText(c, f.2, in: CGRect(x: r.minX + 340, y: r.minY + 160, width: 330, height: 120), size: 34, color: rgb(0x52606D), weight: .bold, align: .left)
                c.restoreGState()
            }
        })
    }

    // 11. The Parent corner
    pages.append(Page(lines: [N("And for you, there's the Parent corner. Choose the daily home jobs, confirm them with a tap, and see how the week went."),
                              N("Only real chores: no studying, no homework, and no pocket money. Just a habit, built a little every day.")],
                      music: .morning) { c, k, _ in
        meshBackground(c, t: k.t, palette: calm, base: 0xEAF4F8)
        drawTablet(c, centre: P(960, 540), width: 1060) { c, r in
            fillRect(c, r, rgb(0xF7F9FB))
            drawLabel(c, "🔒 Parent corner", at: P(r.minX + 230, r.minY + 60), size: 40)
            let jobs = ["🛏️ Make the bed", "🪴 Water the plants", "🍽️ Set the table", "👟 Put shoes away", "🧺 Fold clothes"]
            for (i, j) in jobs.enumerated() {
                let row = CGRect(x: r.minX + 40, y: r.minY + 120 + CGFloat(i) * 78, width: 470, height: 64)
                c.addPath(CGPath(roundedRect: row, cornerWidth: 18, cornerHeight: 18, transform: nil)); c.setFillColor(rgb(0xFFFFFF)); c.fillPath()
                drawText(c, j, in: CGRect(x: row.minX + 20, y: row.minY + 14, width: 360, height: 40), size: 28, color: rgb(C.ink), align: .left)
                let on = step(k.t, 0.8 + Double(i) * 0.3, 1.0 + Double(i) * 0.3)
                let sw = CGRect(x: row.maxX - 90, y: row.minY + 14, width: 70, height: 36)
                c.addPath(CGPath(roundedRect: sw, cornerWidth: 18, cornerHeight: 18, transform: nil)); c.setFillColor(rgb(i < 3 && on > 0.5 ? C.leaf : 0xD5DBE1)); c.fillPath()
                fillEllipse(c, circle(P(sw.minX + 18 + (i < 3 ? 34 * CGFloat(on) : 0), sw.midY), 15), rgb(0xFFFFFF))
            }
            drawLabel(c, "This week", at: P(r.maxX - 260, r.minY + 140), size: 32)
            let days = ["M", "T", "W", "T", "F", "S", "S"]
            let vals: [CGFloat] = [1, 1, 0.5, 1, 1, 0.5, 1]
            for (i, d) in days.enumerated() {
                let g = CGFloat(step(k.t, 1.5 + Double(i) * 0.15, 2.1 + Double(i) * 0.15))
                let x = r.maxX - 470 + CGFloat(i) * 62
                let bh = 220 * vals[i] * g
                c.addPath(CGPath(roundedRect: CGRect(x: x, y: r.minY + 430 - bh, width: 40, height: max(1, bh)), cornerWidth: 12, cornerHeight: 12, transform: nil))
                c.setFillColor(rgb(vals[i] == 1 ? C.sunshine : C.sky)); c.fillPath()
                drawLabel(c, d, at: P(x + 20, r.minY + 460), size: 24, color: rgb(0x52606D))
            }
            drawLabel(c, "5 Good Days ⭐️", at: P(r.maxX - 260, r.minY + 520), size: 34, color: rgb(C.ink), alpha: CGFloat(step(k.t, 2.8, 3.3)))
        }
        chip(c, "No study · No homework · No pocket money", at: P(960, 66), size: 36, fill: C.mint, alpha: CGFloat(step(k.t, k.ls(1), k.ls(1) + 0.5)))
    })

    // 12. Into the story
    pages.append(Page(lines: [N("And every Good Day moves a story forward. Here it is: the story of Bubbles.")], music: .morning,
                      sfx: [Sfx(name: "sfx_whoosh", at: .lineEnd(0, -0.3))], tail: 0.8) { c, k, _ in
        titleBackground(c, t: k.t)
        let open = step(k.t, 0.4, 1.4)
        if open > 0 {
            let book = CGRect(x: 960 - 520 * CGFloat(open), y: 260, width: 1040 * CGFloat(open), height: 560)
            c.saveGState(); glassCard(c, book, fill: 0xFFF8EC); c.restoreGState()
            c.setStrokeColor(rgb(0xE3D3B8)); c.setLineWidth(4); c.move(to: P(960, book.minY + 20)); c.addLine(to: P(960, book.maxY - 20)); c.strokePath()
            for (i, a) in ["⛈️", "🐟", "🪸", "🗺️", "🪼", "🏅"].enumerated() where open > 0.8 {
                let px = i < 3 ? book.minX + 130 + CGFloat(i) * 140 : 960 + 130 + CGFloat(i - 3) * 140
                emoji(c, a, P(px, book.midY + CGFloat(i % 2) * 60 - 30), 100, alpha: CGFloat(step(k.t, 1.4 + Double(i) * 0.2, 1.8 + Double(i) * 0.2)))
            }
        }
    })

    pages += buildStory()

    // 13. Close
    pages.append(Page(lines: [N("AquaKind. Turn screen time into helping time. Small jobs, every single day.")], music: .morning,
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(0.5))], subtitles: false, lead: 1.0, tail: 3.8) { c, k, _ in
        titleBackground(c, t: k.t)
        let pop = easeOutBack(step(k.t, 0.2, 1.0))
        c.saveGState()
        c.translateBy(x: 960, y: 320); c.scaleBy(x: CGFloat(pop), y: CGFloat(pop)); c.translateBy(x: -960, y: -320)
        drawLogoIcon(c, centre: P(960, 320), size: 320, t: k.t)
        c.restoreGState()
        drawWordmark(c, centre: P(960, 590), size: 130, alpha: CGFloat(step(k.t, 0.6, 1.2)))
        chip(c, "Turn screen time into helping time 💛", at: P(960, 735), size: 44, alpha: CGFloat(step(k.t, 1.4, 2.0)))
        for (i, b) in ["Ages 7–12", "For iPad", "Parent corner", "Chores, not homework"].enumerated() {
            chip(c, b, at: P(420 + CGFloat(i) * 360, 860), size: 30, fill: [C.mint, C.lemon, C.pink, 0xCFE8FF][i],
                 alpha: CGFloat(step(k.t, 2.0 + Double(i) * 0.25, 2.4 + Double(i) * 0.25)))
        }
        chip(c, "Coming soon on iPad", at: P(960, 975), size: 34, fill: C.ink, ink: 0xFFFFFF, alpha: CGFloat(step(k.t, 3.4, 4.0)))
        sparkleBurst(c, at: P(960, 320), t: k.t, start: 0.8, radius: 300)
        bokeh(c, t: k.t, count: 10, warm: false)
    })
    return pages
}

// From the earlier pitch: a painted sky.
func paintedSky(_ c: CGContext, _ r: CGRect, t: Double, evening: Bool) {
    if evening {
        linear(c, [rgb(0x6C7BC4), rgb(0xE79A8A), rgb(0xFFD08A)], from: P(0, r.minY), to: P(0, r.maxY))
    } else {
        linear(c, [rgb(0x7EC4F0), rgb(0xCDEBFA), rgb(0xFFF3D6)], from: P(0, r.minY), to: P(0, r.maxY))
        radial(c, [rgb(0xFFF6C8, 0.9), rgb(0xFFF6C8, 0)], at: P(r.maxX - 80, r.minY + 60), radius: r.width * 0.45)
    }
    for i in 0..<4 {
        let x = r.minX + (CGFloat(i) * 0.3 + CGFloat(t * 0.01)).truncatingRemainder(dividingBy: 1.2) * r.width - 60
        let y = r.minY + 40 + CGFloat(i % 2) * 50
        for k in 0..<4 {
            fillEllipse(c, CGRect(x: x + CGFloat(k) * 40, y: y - CGFloat(k % 2) * 18, width: 110, height: 60), rgb(0xFFFFFF, 0.75))
        }
    }
}

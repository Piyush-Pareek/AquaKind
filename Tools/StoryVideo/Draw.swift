import AppKit
import CoreText
import Foundation

// Drawing for the AquaKind story video: colours, text, the fish (same SVG
// paths as the app's BubblesFishView / SimpleFishView), tanks, the river and
// little effects. Everything draws in a 1920 × 1080 space, origin top-left.

let W: CGFloat = 1920
let H: CGFloat = 1080

// MARK: - Maths

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, x)) }
func lerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat { a + (b - a) * CGFloat(t) }
func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint { CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t)) }
func smooth(_ x: Double) -> Double { let t = clamp(x); return t * t * (3 - 2 * t) }
func easeOutBack(_ x: Double) -> Double {
    let t = clamp(x), c1 = 1.70158, c3 = c1 + 1
    return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
}
/// 0 before a, 1 after b, smooth between.
func step(_ t: Double, _ a: Double, _ b: Double) -> Double { smooth((t - a) / max(0.0001, b - a)) }
/// Repeatable "random" number 0…1.
func rnd(_ i: Int, _ salt: Int = 0) -> CGFloat {
    var x = UInt64(truncatingIfNeeded: i &* 73856093 ^ salt &* 19349663 &+ 0x9E3779B9)
    x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33; x = x &* 0xc4ceb9fe1a85ec53; x ^= x >> 33
    return CGFloat(x % 10_000) / 10_000
}
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func deg(_ d: Double) -> CGFloat { CGFloat(d * .pi / 180) }

// MARK: - Colours (the app's Theme)

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}
enum C {
    static let ink: UInt32 = 0x0B3954, cream: UInt32 = 0xFFFDF8, sunshine: UInt32 = 0xFFC93C
    static let leaf: UInt32 = 0x5CC46B, leafDark: UInt32 = 0x2E7D4A, mint: UInt32 = 0x7FE0C4
    static let alertRed: UInt32 = 0xC9372C
    static let coral: UInt32 = 0xFF8A4C, tangerine: UInt32 = 0xFFB347, violet: UInt32 = 0x8E7CF0
    static let lemon: UInt32 = 0xFFE27A, pink: UInt32 = 0xFF8FB8, hotPink: UInt32 = 0xF56FA1
    static let blush: UInt32 = 0xFF5C8A, sky: UInt32 = 0x5B8DEF, waterTop: UInt32 = 0x8EDBEA
    static let waterMid: UInt32 = 0x62CCE1, waterDeep: UInt32 = 0x43B7D4, sand: UInt32 = 0xF3D98B
    static let rock: UInt32 = 0xA9B4C2, rockLight: UInt32 = 0xC3CCD6, coralPlant: UInt32 = 0xFF7A8A
}

func linear(_ c: CGContext, _ colors: [CGColor], from a: CGPoint, to b: CGPoint, locations: [CGFloat]? = nil) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: locations)!
    c.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}
func radial(_ c: CGContext, _ colors: [CGColor], at p: CGPoint, radius: CGFloat) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
    c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
}
func fillRect(_ c: CGContext, _ r: CGRect, _ col: CGColor) { c.setFillColor(col); c.fill(r) }
func fillEllipse(_ c: CGContext, _ r: CGRect, _ col: CGColor) { c.setFillColor(col); c.fillEllipse(in: r) }
func circle(_ p: CGPoint, _ r: CGFloat) -> CGRect { CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2) }

// MARK: - Text

func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight = .heavy) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { return f }
    return base
}
func emojiFont(_ size: CGFloat) -> CTFont { CTFontCreateWithName("AppleColorEmoji" as CFString, size, nil) }

private func attributed(_ s: String, font: CTFont, color: CGColor, align: CTTextAlignment) -> NSAttributedString {
    var alignment = align
    let style = withUnsafeBytes(of: &alignment) { bytes -> CTParagraphStyle in
        var setting = CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size,
                                              value: bytes.baseAddress!)
        return CTParagraphStyleCreate(&setting, 1)
    }
    return NSAttributedString(string: s, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): style,
    ])
}

/// Size of wrapped text inside a maximum width.
func measure(_ s: String, size: CGFloat, width: CGFloat, weight: NSFont.Weight = .heavy) -> CGSize {
    let a = attributed(s, font: roundedFont(size, weight) as CTFont, color: rgb(0), align: .center)
    let fs = CTFramesetterCreateWithAttributedString(a)
    let r = CTFramesetterSuggestFrameSizeWithConstraints(fs, CFRange(location: 0, length: 0), nil,
                                                          CGSize(width: width, height: 2000), nil)
    return CGSize(width: ceil(r.width), height: ceil(r.height))
}

/// Wrapped text, centred, in a rect (top-left origin).
func drawText(_ c: CGContext, _ s: String, in rect: CGRect, size: CGFloat, color: CGColor,
              weight: NSFont.Weight = .heavy, align: CTTextAlignment = .center) {
    let a = attributed(s, font: roundedFont(size, weight) as CTFont, color: color, align: align)
    let fs = CTFramesetterCreateWithAttributedString(a)
    c.saveGState()
    c.translateBy(x: 0, y: rect.maxY)
    c.scaleBy(x: 1, y: -1)
    c.textMatrix = .identity
    let path = CGPath(rect: CGRect(x: rect.minX, y: 0, width: rect.width, height: rect.height), transform: nil)
    let frame = CTFramesetterCreateFrame(fs, CFRange(location: 0, length: 0), path, nil)
    CTFrameDraw(frame, c)
    c.restoreGState()
}

/// One line of text (or emoji) centred on a point.
func drawLabel(_ c: CGContext, _ s: String, at p: CGPoint, size: CGFloat, color: CGColor = rgb(C.ink),
               emoji: Bool = false, alpha: CGFloat = 1, rotation: CGFloat = 0) {
    guard alpha > 0.001 else { return }
    let font: CTFont = emoji ? emojiFont(size) : roundedFont(size) as CTFont
    let line = CTLineCreateWithAttributedString(attributed(s, font: font, color: color, align: .center))
    var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
    let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
    c.saveGState()
    c.setAlpha(alpha)
    c.translateBy(x: p.x, y: p.y)
    c.rotate(by: rotation)
    c.scaleBy(x: 1, y: -1)
    c.textMatrix = .identity
    c.textPosition = CGPoint(x: -width / 2, y: -(ascent - descent) / 2)
    CTLineDraw(line, c)
    c.restoreGState()
}
func emoji(_ c: CGContext, _ s: String, _ p: CGPoint, _ size: CGFloat, alpha: CGFloat = 1, rotation: CGFloat = 0) {
    drawLabel(c, s, at: p, size: size, emoji: true, alpha: alpha, rotation: rotation)
}

// MARK: - Fish paint

struct Paint {
    var body: UInt32, tail: UInt32, fins: UInt32, side: UInt32, stripe: UInt32?
    static let classic = Paint(body: C.coral, tail: C.tangerine, fins: C.tangerine, side: C.tangerine, stripe: C.violet)
    static let mum = Paint(body: C.pink, tail: C.hotPink, fins: C.hotPink, side: C.hotPink, stripe: C.lemon)
    static let elder = Paint(body: 0x8FB3D9, tail: 0x5B8DEF, fins: 0x5B8DEF, side: 0xC3CCD6, stripe: 0xFFE27A)
    static let white = Paint(body: 0xFFFFFF, tail: 0xFFFFFF, fins: 0xFFFFFF, side: 0xFFFFFF, stripe: nil)
}
enum Mood { case normal, giggle, sad, worried }

// MARK: - Bubbles-shaped fish (from BubblesFishView's SVG paths)

private let fishTail: CGPath = {
    let p = CGMutablePath()
    p.move(to: P(-80, 0))
    p.addCurve(to: P(-160, -58), control1: P(-110, -20), control2: P(-140, -62))
    p.addCurve(to: P(-160, 58), control1: P(-150, -20), control2: P(-150, 20))
    p.addCurve(to: P(-80, 0), control1: P(-140, 62), control2: P(-110, 20))
    p.closeSubpath(); return p
}()
private let fishBottomFin: CGPath = {
    let p = CGMutablePath(); p.move(to: P(-14, 60)); p.addQuadCurve(to: P(40, 62), control: P(6, 104)); p.closeSubpath(); return p
}()
private let fishTopFin: CGPath = {
    let p = CGMutablePath(); p.move(to: P(-44, -58))
    p.addCurve(to: P(46, -60), control1: P(-24, -118), control2: P(30, -112)); p.closeSubpath(); return p
}()
private let fishBody = CGPath(ellipseIn: CGRect(x: -95, y: -70, width: 190, height: 140), transform: nil)
private let fishSideFin: CGPath = {
    let p = CGMutablePath(); p.move(to: P(6, 18))
    p.addCurve(to: P(-40, 50), control1: P(-14, 22), control2: P(-32, 36))
    p.addCurve(to: P(6, 18), control1: P(-18, 52), control2: P(0, 42)); p.closeSubpath(); return p
}()

struct FishLook {
    var at: CGPoint
    var scale: CGFloat = 1
    var left = false
    var time: Double = 0
    var paint: Paint? = .classic
    var dotted = false
    var mood: Mood = .normal
    var blink = false
    /// World point the eyes look at.
    var look: CGPoint? = nil
    var rotation: CGFloat = 0
    var lashes = false
    var alpha: CGFloat = 1
    var glow: UInt32? = nil
}

/// Draws a Bubbles-shaped fish (Bubbles, Mum, the river elder).
func drawBigFish(_ c: CGContext, _ f: FishLook) {
    guard f.alpha > 0.001 else { return }
    let paint = f.paint ?? .white
    let ink = rgb(C.ink)
    c.saveGState()
    c.setAlpha(f.alpha)
    if let g = f.glow {
        c.saveGState(); radial(c, [rgb(g, 0.55), rgb(g, 0)], at: f.at, radius: 170 * f.scale); c.restoreGState()
    }
    c.translateBy(x: f.at.x, y: f.at.y)
    c.rotate(by: f.rotation)
    c.scaleBy(x: f.left ? -f.scale : f.scale, y: f.scale)
    c.setLineCap(.round); c.setLineJoin(.round)
    let dash: [CGFloat] = f.dotted ? [12, 9] : []
    let big = CGRect(x: -400, y: -400, width: 800, height: 800)

    // Tail, wagging around where it meets the body.
    c.saveGState()
    c.translateBy(x: -80, y: 0); c.rotate(by: deg(sin(f.time * 5) * 8)); c.translateBy(x: 80, y: 0)
    c.addPath(fishTail); c.setFillColor(rgb(paint.tail)); c.fillPath()
    c.saveGState()
    c.addRect(big); c.addPath(fishBody); c.clip(using: .evenOdd)
    c.addPath(fishTail); c.setStrokeColor(ink); c.setLineWidth(4); c.setLineDash(phase: 0, lengths: dash); c.strokePath()
    c.restoreGState()
    c.restoreGState()

    // Colours
    c.addPath(fishTopFin); c.addPath(fishBottomFin); c.setFillColor(rgb(paint.fins)); c.fillPath()
    c.addPath(fishBody); c.setFillColor(rgb(paint.body)); c.fillPath()
    if let s = paint.stripe {
        c.saveGState(); c.addPath(fishBody); c.clip()
        c.setFillColor(rgb(s))
        c.fill(CGRect(x: -52, y: -80, width: 24, height: 160)); c.fill(CGRect(x: -12, y: -80, width: 18, height: 160))
        c.restoreGState()
    }
    c.addPath(fishSideFin); c.setFillColor(rgb(paint.side)); c.fillPath()
    if f.paint != nil { fillEllipse(c, CGRect(x: 24, y: 6, width: 20, height: 20), rgb(C.blush, 0.35)) }

    // Outlines (fins stop at the body)
    c.setStrokeColor(ink); c.setLineWidth(4); c.setLineDash(phase: 0, lengths: dash)
    c.saveGState()
    c.addRect(big); c.addPath(fishBody); c.clip(using: .evenOdd)
    c.addPath(fishTopFin); c.addPath(fishBottomFin); c.strokePath()
    c.restoreGState()
    c.addPath(fishBody); c.strokePath()
    c.setLineWidth(3.5); c.addPath(fishSideFin); c.strokePath()
    c.setLineDash(phase: 0, lengths: [])

    drawBigFace(c, f)
    c.restoreGState()
}

private func drawBigFace(_ c: CGContext, _ f: FishLook) {
    let ink = rgb(C.ink)
    let eyeCentre = P(45, -18)
    let eye = CGRect(x: 24, y: -39, width: 42, height: 42)
    fillEllipse(c, eye, rgb(0xFFFFFF))
    c.setStrokeColor(ink); c.setLineWidth(4); c.strokeEllipse(in: eye)
    c.setLineCap(.round)
    if f.lashes {
        c.setLineWidth(4)
        for (a, b) in [(P(34, -38), P(28, -50)), (P(45, -40), P(45, -53)), (P(56, -38), P(62, -50))] {
            c.move(to: a); c.addLine(to: b)
        }
        c.strokePath()
    }
    if f.mood == .giggle {
        c.setLineWidth(5); c.move(to: P(34, -12)); c.addQuadCurve(to: P(58, -12), control: P(46, -30)); c.strokePath()
    } else if f.blink {
        c.setLineWidth(5); c.move(to: P(31, -16)); c.addQuadCurve(to: P(59, -16), control: P(45, -9)); c.strokePath()
    } else {
        var offset = P(5, 2)
        if let look = f.look {
            // World point into the fish's own coordinates.
            let lx = (look.x - f.at.x) / f.scale * (f.left ? -1 : 1), ly = (look.y - f.at.y) / f.scale
            let dx = lx - eyeCentre.x, dy = ly - eyeCentre.y
            let d = max(1, hypot(dx, dy)), reach = min(9, d / 5)
            offset = P(dx / d * reach, dy / d * reach)
        }
        let pupil = P(eyeCentre.x + offset.x, eyeCentre.y + offset.y)
        fillEllipse(c, circle(pupil, 10), ink)
        fillEllipse(c, CGRect(x: pupil.x, y: pupil.y - 9, width: 8, height: 8), rgb(0xFFFFFF))
    }
    if f.mood == .worried || f.mood == .sad {
        c.setLineWidth(4.5); c.move(to: P(27, -50)); c.addLine(to: P(58, -45)); c.strokePath()
    }
    switch f.mood {
    case .giggle:
        c.move(to: P(56, 24)); c.addQuadCurve(to: P(82, 24), control: P(69, 44)); c.closePath()
        c.setFillColor(ink); c.fillPath()
    case .worried, .sad:
        c.setLineWidth(4); c.move(to: P(60, 34)); c.addQuadCurve(to: P(78, 32), control: P(69, 24)); c.strokePath()
    case .normal:
        fillEllipse(c, CGRect(x: 61, y: 22, width: 14, height: 16), ink)
    }
}

/// A Bubbles fish that gets its colour back: white first, then colour
/// spreads from the middle as a growing circle.
func drawFishReveal(_ c: CGContext, _ f: FishLook, progress: Double) {
    var white = f; white.paint = nil; white.dotted = progress < 0.02
    drawBigFish(c, white)
    guard progress > 0.001 else { return }
    c.saveGState()
    let r = CGFloat(progress) * 230 * f.scale
    let blob = CGMutablePath()
    for i in 0...48 {
        let a = Double(i) / 48 * 2 * .pi
        let w = 1 + 0.08 * sin(a * 5 + progress * 12)
        let p = P(f.at.x + CGFloat(cos(a)) * r * CGFloat(w), f.at.y + CGFloat(sin(a)) * r * CGFloat(w))
        if i == 0 { blob.move(to: p) } else { blob.addLine(to: p) }
    }
    blob.closeSubpath()
    c.addPath(blob); c.clip()
    drawBigFish(c, f)
    c.restoreGState()

}

// MARK: - Small fish (SimpleFishView)

struct SmallFish {
    var at: CGPoint
    var scale: CGFloat = 1
    var left = false
    var time: Double = 0
    var body: UInt32 = C.mint
    var fin: UInt32 = C.lemon
    var blink = false
    var alpha: CGFloat = 1
    var rotation: CGFloat = 0
    var dotted = false
    var white = false
}

func drawSmallFish(_ c: CGContext, _ f: SmallFish) {
    guard f.alpha > 0.001 else { return }
    let ink = rgb(C.ink)
    c.saveGState()
    c.setAlpha(f.alpha)
    c.translateBy(x: f.at.x, y: f.at.y)
    c.rotate(by: f.rotation)
    c.scaleBy(x: f.left ? -f.scale : f.scale, y: f.scale)
    c.setLineWidth(3.5); c.setLineCap(.round); c.setLineJoin(.round); c.setStrokeColor(ink)
    c.setLineDash(phase: 0, lengths: f.dotted ? [9, 7] : [])
    let bodyColor = rgb(f.white ? 0xFFFFFF : f.body), finColor = rgb(f.white ? 0xFFFFFF : f.fin)

    c.saveGState()
    c.translateBy(x: -44, y: 0); c.rotate(by: deg(sin(f.time * 6 + 1) * 10)); c.translateBy(x: 44, y: 0)
    let tail = CGMutablePath(); tail.move(to: P(-44, 0)); tail.addLine(to: P(-80, -26))
    tail.addQuadCurve(to: P(-80, 26), control: P(-72, 0)); tail.closeSubpath()
    c.addPath(tail); c.setFillColor(finColor); c.fillPath(); c.addPath(tail); c.strokePath()
    c.restoreGState()

    let top = CGMutablePath(); top.move(to: P(-12, -30)); top.addQuadCurve(to: P(24, -28), control: P(4, -56)); top.closeSubpath()
    c.addPath(top); c.setFillColor(finColor); c.fillPath(); c.addPath(top); c.strokePath()
    let body = CGRect(x: -50, y: -34, width: 100, height: 68)
    fillEllipse(c, body, bodyColor); c.strokeEllipse(in: body)
    c.setLineDash(phase: 0, lengths: [])
    let eye = CGRect(x: 12, y: -18, width: 20, height: 20)
    fillEllipse(c, eye, rgb(0xFFFFFF)); c.setLineWidth(3); c.strokeEllipse(in: eye)
    if f.blink {
        c.move(to: P(14, -8)); c.addQuadCurve(to: P(30, -8), control: P(22, -3)); c.strokePath()
    } else {
        fillEllipse(c, CGRect(x: 19, y: -12, width: 10, height: 10), ink)
    }
    c.move(to: P(30, 10)); c.addQuadCurve(to: P(46, 10), control: P(38, 18)); c.strokePath()
    c.restoreGState()
}

// MARK: - Jellyfish

/// Jellyfish drawn inside a dark tank are kept and drawn again after the
/// night darkness, so they really glow.
struct JellyCall { var p: CGPoint; var s: CGFloat; var t: Double; var color: UInt32; var alpha: CGFloat }
nonisolated(unsafe) var deferredJellies: [JellyCall]? = nil

func drawJelly(_ c: CGContext, at p: CGPoint, scale s: CGFloat, time t: Double, color: UInt32, alpha: CGFloat = 1) {
    guard alpha > 0.001 else { return }
    if deferredJellies != nil {
        deferredJellies?.append(JellyCall(p: p, s: s, t: t, color: color, alpha: alpha))
        return
    }
    c.saveGState()
    c.setAlpha(alpha)
    // A soft light that adds to the water around it, pulsing gently.
    let glowPulse = CGFloat(0.8 + 0.2 * sin(t * 2.2))
    c.saveGState()
    c.setBlendMode(.plusLighter)
    radial(c, [rgb(color, 0.75 * glowPulse), rgb(color, 0.25 * glowPulse), rgb(color, 0)], at: p, radius: 300 * s)
    radial(c, [rgb(0xFFFFFF, 0.45 * glowPulse), rgb(0xFFFFFF, 0)], at: P(p.x, p.y - 20 * s), radius: 110 * s)
    for i in 0..<8 {
        let a = t * 0.7 + Double(i) * 0.785
        let q = P(p.x + CGFloat(cos(a)) * 150 * s, p.y + 40 * s + CGFloat(sin(a * 1.3)) * 110 * s)
        fillEllipse(c, circle(q, (3 + CGFloat(i % 3)) * s * 1.5), rgb(color, 0.8 * glowPulse))
    }
    c.restoreGState()
    c.translateBy(x: p.x, y: p.y); c.scaleBy(x: s, y: s)
    let pulse = CGFloat(1 + 0.06 * sin(t * 3))
    c.setLineCap(.round)
    for i in 0..<5 {
        let x = CGFloat(i - 2) * 22
        c.move(to: P(x, 20))
        for k in 1...6 {
            let y = 20 + CGFloat(k) * 22
            c.addLine(to: P(x + CGFloat(sin(t * 3 + Double(k) * 0.8 + Double(i))) * 9, y))
        }
        c.setStrokeColor(rgb(color, 0.9)); c.setLineWidth(6); c.strokePath()
    }
    let dome = CGMutablePath()
    dome.move(to: P(-75 * pulse, 24))
    dome.addCurve(to: P(75 * pulse, 24), control1: P(-80 * pulse, -95), control2: P(80 * pulse, -95))
    dome.addQuadCurve(to: P(-75 * pulse, 24), control: P(0, 40))
    c.addPath(dome); c.setFillColor(rgb(color, 0.95)); c.fillPath()
    c.addPath(dome); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(4); c.strokePath()
    fillEllipse(c, CGRect(x: -40, y: -50, width: 34, height: 20), rgb(0xFFFFFF, 0.45))
    fillEllipse(c, circle(P(-22, -8), 7), rgb(C.ink)); fillEllipse(c, circle(P(22, -8), 7), rgb(C.ink))
    c.setStrokeColor(rgb(C.ink)); c.setLineWidth(4)
    c.move(to: P(-10, 8)); c.addQuadCurve(to: P(10, 8), control: P(0, 16)); c.strokePath()
    c.restoreGState()
}

// MARK: - Effects

func risingBubbles(_ c: CGContext, in r: CGRect, t: Double, count: Int, seed: Int = 1, alpha: CGFloat = 0.8) {
    c.setLineWidth(3)
    for i in 0..<count {
        let speed = 60 + rnd(i, seed) * 90
        let size = 6 + rnd(i, seed + 1) * 16
        let travel = r.height + 60
        let y = r.maxY + 30 - (CGFloat(t) * speed + rnd(i, seed + 2) * travel).truncatingRemainder(dividingBy: travel)
        let x = r.minX + rnd(i, seed + 3) * r.width + CGFloat(sin(t * 2 + Double(i))) * 10
        c.setStrokeColor(rgb(0xFFFFFF, alpha)); c.strokeEllipse(in: circle(P(x, y), size))
        fillEllipse(c, circle(P(x - size * 0.35, y - size * 0.35), size * 0.25), rgb(0xFFFFFF, alpha))
    }
}

/// Hearts floating up from a point, starting at `start`.
func hearts(_ c: CGContext, from p: CGPoint, t: Double, start: Double, count: Int = 6, symbol: String = "💛", spread: CGFloat = 1) {
    for i in 0..<count {
        let local = t - start - Double(i) * 0.35
        guard local > 0, local < 2.4 else { continue }
        let k = local / 2.4
        let x = p.x + (rnd(i, 7) - 0.5) * 160 * spread + CGFloat(sin(local * 3 + Double(i))) * 14
        let y = p.y - CGFloat(k) * 220
        emoji(c, symbol, P(x, y), 46 + rnd(i, 8) * 26, alpha: CGFloat(1 - k * k))
    }
}

func star(_ c: CGContext, _ p: CGPoint, _ r: CGFloat, color: CGColor) {
    let path = CGMutablePath()
    for i in 0..<8 {
        let a = Double(i) / 8 * 2 * .pi - .pi / 2
        let rr = i % 2 == 0 ? r : r * 0.32
        let q = P(p.x + CGFloat(cos(a)) * rr, p.y + CGFloat(sin(a)) * rr)
        if i == 0 { path.move(to: q) } else { path.addLine(to: q) }
    }
    path.closeSubpath()
    c.addPath(path); c.setFillColor(color); c.fillPath()
}

/// A burst of sparkles around a point.
func sparkleBurst(_ c: CGContext, at p: CGPoint, t: Double, start: Double, radius: CGFloat = 220, count: Int = 12) {
    let local = t - start
    guard local > 0, local < 1.6 else { return }
    let k = local / 1.6
    for i in 0..<count {
        let a = Double(i) / Double(count) * 2 * .pi + Double(rnd(i, 3))
        let d = radius * CGFloat(easeOutBack(min(1, k * 1.6))) * (0.6 + rnd(i, 4) * 0.5)
        let q = P(p.x + CGFloat(cos(a)) * d, p.y + CGFloat(sin(a)) * d)
        star(c, q, (14 + rnd(i, 5) * 14) * CGFloat(1 - k), color: rgb(i % 3 == 0 ? 0xFFFFFF : C.sunshine))
    }
}

/// Twinkling sparkles scattered in a rect.
func twinkles(_ c: CGContext, in r: CGRect, t: Double, count: Int, seed: Int = 9, color: UInt32 = 0xFFFFFF) {
    for i in 0..<count {
        let phase = Double(rnd(i, seed)) * 6
        let a = max(0, sin(t * 2.2 + phase))
        let p = P(r.minX + rnd(i, seed + 1) * r.width, r.minY + rnd(i, seed + 2) * r.height)
        star(c, p, 6 + 12 * CGFloat(a), color: rgb(color, CGFloat(a)))
    }
}

func confetti(_ c: CGContext, t: Double, count: Int = 90, alpha: CGFloat = 1) {
    let colors = [C.coral, C.sunshine, C.mint, C.violet, C.pink, C.sky, C.leaf]
    for i in 0..<count {
        let speed = 120 + rnd(i, 11) * 160
        let y = (CGFloat(t) * speed + rnd(i, 12) * (H + 100)).truncatingRemainder(dividingBy: H + 100) - 50
        let x = rnd(i, 13) * W + CGFloat(sin(t * 2 + Double(i))) * 30
        c.saveGState()
        c.translateBy(x: x, y: y); c.rotate(by: CGFloat(t * 4) + rnd(i, 14) * 6)
        c.setFillColor(rgb(colors[i % colors.count], alpha))
        c.fill(CGRect(x: -9, y: -5, width: 18, height: 10))
        c.restoreGState()
    }
}

func zzz(_ c: CGContext, from p: CGPoint, t: Double, alpha: CGFloat = 1) {
    for i in 0..<3 {
        let local = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
        let q = P(p.x + CGFloat(local) * 60 + CGFloat(i) * 6, p.y - CGFloat(local) * 120)
        drawLabel(c, "z", at: q, size: 34 + CGFloat(local) * 30, color: rgb(0xFFFFFF), alpha: alpha * CGFloat(sin(local * .pi)))
    }
}

func rain(_ c: CGContext, t: Double, alpha: CGFloat = 0.55) {
    c.setStrokeColor(rgb(0xBFD8F0, alpha)); c.setLineWidth(3); c.setLineCap(.round)
    for i in 0..<160 {
        let speed = 1500 + rnd(i, 21) * 700
        let y = (CGFloat(t) * speed + rnd(i, 22) * H).truncatingRemainder(dividingBy: H + 80) - 40
        let x = (rnd(i, 23) * (W + 300) - CGFloat(t) * 200 + 4000).truncatingRemainder(dividingBy: W + 300) - 100
        c.move(to: P(x, y)); c.addLine(to: P(x - 14, y + 46))
    }
    c.strokePath()
}

/// Lightning: a bright flash and a bolt, at given times.
func lightning(_ c: CGContext, t: Double, at times: [Double]) {
    for (n, s) in times.enumerated() {
        let local = t - s
        guard local > 0, local < 0.7 else { continue }
        let a = CGFloat(local < 0.08 ? 1 : max(0, 1 - (local - 0.08) / 0.6))
        fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(0xFFFFFF, 0.55 * a))
        let x0 = 400 + rnd(n, 31) * 1100
        let bolt = CGMutablePath(); bolt.move(to: P(x0, -10))
        var x = x0
        for k in 1...6 { x += (rnd(n * 10 + k, 32) - 0.5) * 120; bolt.addLine(to: P(x, CGFloat(k) * 55)) }
        c.addPath(bolt); c.setStrokeColor(rgb(0xFFF6A8, a)); c.setLineWidth(9); c.setLineJoin(.round); c.strokePath()
    }
}

// MARK: - Speech and thought bubbles

func speechBubble(_ c: CGContext, text: String, anchor: CGPoint, pop: Double, whisper: Bool = false, size: CGFloat = 40) {
    guard pop > 0.001 else { return }
    let maxW: CGFloat = 640
    let ts = measure(text, size: size, width: maxW)
    let pad: CGFloat = 26
    let bw = ts.width + pad * 2, bh = ts.height + pad * 1.4
    var x = anchor.x - bw / 2
    x = min(W - 30 - bw, max(30, x))
    var y = anchor.y - 40 - bh
    let below = y < 20
    if below { y = anchor.y + 60 }
    let rect = CGRect(x: x, y: y, width: bw, height: bh)
    let s = CGFloat(easeOutBack(pop))
    c.saveGState()
    c.setAlpha(CGFloat(min(1, pop * 3)))
    let tip = below ? P(anchor.x, anchor.y + 20) : P(anchor.x, anchor.y - 8)
    c.translateBy(x: tip.x, y: tip.y); c.scaleBy(x: s, y: s); c.translateBy(x: -tip.x, y: -tip.y)
    let fill = whisper ? rgb(0xE9E4FF) : rgb(C.cream)
    let tailBase = min(rect.maxX - 50, max(rect.minX + 50, anchor.x))
    let path = CGMutablePath()
    path.addRoundedRect(in: rect, cornerWidth: 30, cornerHeight: 30)
    let tailPath = CGMutablePath()
    if below {
        tailPath.move(to: P(tailBase - 22, rect.minY + 2)); tailPath.addLine(to: tip); tailPath.addLine(to: P(tailBase + 22, rect.minY + 2))
    } else {
        tailPath.move(to: P(tailBase - 22, rect.maxY - 2)); tailPath.addLine(to: tip); tailPath.addLine(to: P(tailBase + 22, rect.maxY - 2))
    }
    c.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: rgb(0, 0.25))
    c.addPath(path); c.addPath(tailPath); c.setFillColor(fill); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5); c.setLineJoin(.round)
    if whisper { c.setLineDash(phase: 0, lengths: [14, 10]) }
    c.addPath(path); c.strokePath()
    c.addPath(tailPath); c.strokePath()
    c.setLineDash(phase: 0, lengths: [])
    // Cover the line where the tail meets the box.
    c.setFillColor(fill)
    c.fill(CGRect(x: tailBase - 19, y: below ? rect.minY - 1 : rect.maxY - 5, width: 38, height: 7))
    drawText(c, text, in: CGRect(x: rect.minX + pad, y: rect.minY + pad * 0.7, width: ts.width, height: ts.height + 4),
             size: size, color: rgb(C.ink))
    c.restoreGState()
}

func thoughtBubble(_ c: CGContext, from p: CGPoint, to q: CGPoint, content: String, pop: Double) {
    guard pop > 0.001 else { return }
    c.saveGState(); c.setAlpha(CGFloat(min(1, pop * 2)))
    for k in 0..<3 {
        let m = lerp(p, q, Double(k + 1) / 4)
        let r: CGFloat = 10 + CGFloat(k) * 8
        fillEllipse(c, circle(m, r), rgb(C.cream)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(4); c.strokeEllipse(in: circle(m, r))
    }
    let s = CGFloat(easeOutBack(pop))
    let cloud = CGMutablePath()
    for (dx, dy, r) in [(-70.0, 0.0, 70.0), (0, -30, 85), (75, 0, 70), (0, 30, 70)] {
        cloud.addEllipse(in: circle(P(q.x + CGFloat(dx) * s, q.y + CGFloat(dy) * s), CGFloat(r) * s))
    }
    c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5)
    c.addPath(cloud); c.strokePath()
    c.addPath(cloud); c.setFillColor(rgb(C.cream)); c.fillPath()
    emoji(c, content, q, 90 * s)
    c.restoreGState()
}

/// Narrator captions: white text on a soft dark fade, spoken words turn yellow.
func subtitle(_ c: CGContext, _ text: String, alpha: Double, spoken: Double = 1) {
    guard alpha > 0.001 else { return }
    let maxW: CGFloat = 1500
    let size: CGFloat = 46
    let ts = measure(text, size: size, width: maxW, weight: .bold)
    c.saveGState(); c.setAlpha(CGFloat(alpha))
    let band = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [rgb(0, 0), rgb(0, 0.62)] as CFArray, locations: [0, 1])!
    let top = H - ts.height - 150
    c.drawLinearGradient(band, start: P(0, top), end: P(0, H), options: [])
    let rect = CGRect(x: (W - ts.width) / 2, y: H - 60 - ts.height, width: ts.width, height: ts.height + 6)
    let count = Int((Double(text.count) * spoken).rounded())
    let a = NSMutableAttributedString(string: text)
    let font = roundedFont(size, .bold) as CTFont
    var alignment = CTTextAlignment.center
    let style = withUnsafeBytes(of: &alignment) { bytes -> CTParagraphStyle in
        var setting = CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: bytes.baseAddress!)
        return CTParagraphStyleCreate(&setting, 1)
    }
    let full = NSRange(location: 0, length: (text as NSString).length)
    a.addAttribute(NSAttributedString.Key(kCTFontAttributeName as String), value: font, range: full)
    a.addAttribute(NSAttributedString.Key(kCTParagraphStyleAttributeName as String), value: style, range: full)
    a.addAttribute(NSAttributedString.Key(kCTForegroundColorAttributeName as String), value: rgb(0xFFFFFF), range: full)
    let spokenLen = (String(text.prefix(count)) as NSString).length
    if spokenLen > 0 {
        a.addAttribute(NSAttributedString.Key(kCTForegroundColorAttributeName as String), value: rgb(0xFFD54A), range: NSRange(location: 0, length: spokenLen))
    }
    let fs = CTFramesetterCreateWithAttributedString(a)
    c.setShadow(offset: CGSize(width: 0, height: 3), blur: 10, color: rgb(0, 0.6))
    c.translateBy(x: 0, y: rect.maxY); c.scaleBy(x: 1, y: -1)
    c.textMatrix = .identity
    let path = CGPath(rect: CGRect(x: rect.minX, y: 0, width: rect.width, height: rect.height), transform: nil)
    CTFrameDraw(CTFramesetterCreateFrame(fs, CFRange(location: 0, length: 0), path, nil), c)
    c.restoreGState()
}

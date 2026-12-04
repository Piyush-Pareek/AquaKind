import AppKit
import Foundation

// The AquaKind story (AquaKind/Model/Story.swift), page by page, with who
// says what and what moves on screen.

enum Voice: String, CaseIterable {
    case narrator, mother, child, bubbles, mum, friend, jelly, elder
    /// Only the Mac's two natural Indian English voices (Aman and Tara), each
    /// character made different with gentle changes of pitch and speed.
    var style: (id: String, rate: Float, pitch: Float, volume: Float) {
        switch self {
        case .narrator: (Self.aman, 0.47, 1.0, 1.0)     // calm storyteller
        case .mother: (Self.tara, 0.49, 1.0, 1.0)       // Aarav's mum
        case .child: (Self.tara, 0.53, 1.3, 1.0)        // Aarav, 9
        case .bubbles: (Self.aman, 0.52, 1.5, 1.0)      // Bubbles the fish: bright and bubbly
        case .mum: (Self.tara, 0.46, 1.12, 1.0)         // Bubbles' Mum: warm
        case .friend: (Self.tara, 0.54, 1.6, 0.95)      // Pip and the river fish
        case .jelly: (Self.tara, 0.4, 1.35, 0.8)        // whispering jellyfish
        case .elder: (Self.aman, 0.41, 0.8, 1.0)        // the river elder: slow and deep
        }
    }
    static let aman = "com.apple.voice.Aman.premium"
    static let tara = "com.apple.voice.Tara.premium"
}

struct Line {
    var voice: Voice
    var text: String
    /// Who is talking on screen (a speech bubble there); nil = narrator subtitle.
    var speaker: String?
}
func N(_ s: String) -> Line { Line(voice: .narrator, text: s, speaker: nil) }
func B(_ s: String) -> Line { Line(voice: .bubbles, text: s, speaker: "B") }
func M(_ s: String) -> Line { Line(voice: .mum, text: s, speaker: "M") }
func F(_ s: String) -> Line { Line(voice: .friend, text: s, speaker: "F") }
func J(_ s: String) -> Line { Line(voice: .jelly, text: s, speaker: "J") }
func E(_ s: String) -> Line { Line(voice: .elder, text: s, speaker: "E") }
func MO(_ s: String) -> Line { Line(voice: .mother, text: s, speaker: "MO") }
func KID(_ s: String) -> Line { Line(voice: .child, text: s, speaker: "KID") }

enum Music: String { case morning = "music_morning", night = "music_night", play = "music_play" }

enum SfxTime { case page(Double), lineStart(Int, Double), lineEnd(Int, Double) }
struct Sfx { var name: String; var at: SfxTime; var volume: Float = 0.55 }

/// The page's own clock, with when each line starts and ends.
struct Clock {
    var t: Double
    var d: Double
    var starts: [Double]
    var ends: [Double]
    func ls(_ i: Int) -> Double { starts[min(i, starts.count - 1)] }
    func le(_ i: Int) -> Double { ends[min(i, ends.count - 1)] }
    func speaking(_ i: Int) -> Bool { i < starts.count && t >= starts[i] && t <= ends[i] }
}

/// Where each speaker is this frame, for speech bubbles.
final class Stage { var anchors: [String: CGPoint] = [:] }

struct Page {
    var lines: [Line]
    var music: Music = .morning
    var sfx: [Sfx] = []
    var subtitles = true
    var lead: Double = 0.8
    var tail: Double = 1.4
    var draw: (CGContext, Clock, Stage) -> Void
}

// MARK: - Helpers for moving fish

func bob(_ t: Double, _ phase: Double = 0, _ a: CGFloat = 10) -> CGFloat { CGFloat(sin(t * 1.8 + phase)) * a }

struct Swim { var pos: CGPoint; var left: Bool }
func loop(_ t: Double, _ centre: CGPoint, rx: CGFloat, ry: CGFloat, speed: Double, phase: Double = 0) -> Swim {
    let a = t * speed + phase
    return Swim(pos: P(centre.x + CGFloat(cos(a)) * rx, centre.y + CGFloat(sin(a * 2)) * ry), left: sin(a) * speed > 0)
}

let friendColours: [(UInt32, UInt32)] = [(C.sky, C.lemon), (C.violet, C.pink), (C.leaf, C.mint),
                                          (C.pink, C.sunshine), (C.sunshine, C.coral), (C.mint, C.sky),
                                          (C.coral, C.lemon), (C.lemon, C.violet)]

@discardableResult
func bubbles(_ c: CGContext, _ s: Stage, _ p: CGPoint, scale: CGFloat = 0.8, left: Bool = false, t: Double,
             mood: Mood = .normal, look: CGPoint? = nil, blink: Bool = false, rot: CGFloat = 0, paint: Paint? = .classic,
             dotted: Bool = false, alpha: CGFloat = 1) -> CGPoint {
    drawBigFish(c, FishLook(at: p, scale: scale, left: left, time: t, paint: paint, dotted: dotted, mood: mood,
                            blink: blink || blinkNow(t, 0.3), look: look, rotation: rot, alpha: alpha))
    s.anchors["B"] = P(p.x, p.y - 100 * scale)
    return p
}
func mum(_ c: CGContext, _ s: Stage, _ p: CGPoint, scale: CGFloat = 1, left: Bool = false, t: Double,
         mood: Mood = .normal, look: CGPoint? = nil, blink: Bool = false, rot: CGFloat = 0) {
    drawBigFish(c, FishLook(at: p, scale: scale, left: left, time: t + 0.7, paint: .mum, mood: mood,
                            blink: blink || blinkNow(t, 1.9), look: look, rotation: rot, lashes: true))
    s.anchors["M"] = P(p.x, p.y - 110 * scale)
}
func pip(_ c: CGContext, _ s: Stage, _ p: CGPoint, scale: CGFloat = 1.2, left: Bool = false, t: Double, blink: Bool = false, rot: CGFloat = 0) {
    drawSmallFish(c, SmallFish(at: p, scale: scale, left: left, time: t, body: C.mint, fin: C.lemon,
                               blink: blink || blinkNow(t, 2.6), rotation: rot))
    s.anchors["F"] = P(p.x, p.y - 55 * scale)
}
func friend(_ c: CGContext, _ i: Int, _ p: CGPoint, scale: CGFloat = 1, left: Bool = false, t: Double, blink: Bool = false, rot: CGFloat = 0) {
    let col = friendColours[i % friendColours.count]
    drawSmallFish(c, SmallFish(at: p, scale: scale, left: left, time: t + Double(i), body: col.0, fin: col.1,
                               blink: blink || blinkNow(t, Double(i) * 1.3), rotation: rot))
}
/// A quick blink every few seconds.
func blinkNow(_ t: Double, _ phase: Double) -> Bool { (t + phase).truncatingRemainder(dividingBy: 3.7) < 0.12 }

/// A wiggle while a fish talks.
func talkWiggle(_ k: Clock, _ line: Int) -> CGFloat { k.speaking(line) ? CGFloat(sin(k.t * 14)) * 0.05 : 0 }

func bigTitle(_ c: CGContext, _ text: String, at p: CGPoint, size: CGFloat, alpha: CGFloat = 1) {
    for (dx, dy) in [(-5, 0), (5, 0), (0, -5), (0, 5), (-4, -4), (4, 4), (-4, 4), (4, -4), (0, 10)] {
        drawLabel(c, text, at: P(p.x + CGFloat(dx), p.y + CGFloat(dy)), size: size, color: rgb(C.ink), alpha: alpha)
    }
    drawLabel(c, text, at: p, size: size, color: rgb(0xFFFFFF), alpha: alpha)
}

func pill(_ c: CGContext, _ text: String, at p: CGPoint, size: CGFloat = 40, fill: UInt32 = C.sunshine, alpha: CGFloat = 1) {
    guard alpha > 0.001 else { return }
    let ts = measure(text, size: size, width: 1400)
    let r = CGRect(x: p.x - ts.width / 2 - 30, y: p.y - ts.height / 2 - 12, width: ts.width + 60, height: ts.height + 24)
    c.saveGState(); c.setAlpha(alpha)
    let path = CGPath(roundedRect: r, cornerWidth: r.height / 2, cornerHeight: r.height / 2, transform: nil)
    c.addPath(path); c.setFillColor(rgb(fill)); c.fillPath()
    c.addPath(path); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5); c.strokePath()
    drawText(c, text, in: CGRect(x: r.minX + 30, y: r.minY + 12, width: ts.width, height: ts.height + 4), size: size, color: rgb(C.ink))
    c.restoreGState()
}

/// Draws one scene over another, fading the second in.
func crossfade(_ c: CGContext, _ amount: Double, _ a: () -> Void, _ b: () -> Void) {
    if amount < 1 { a() }
    if amount > 0 {
        c.saveGState(); c.setAlpha(CGFloat(amount)); c.beginTransparencyLayer(auxiliaryInfo: nil)
        b()
        c.endTransparencyLayer(); c.restoreGState()
    }
}

func raindrop(_ c: CGContext, x: CGFloat, start: Double, t: Double, groundY: CGFloat) {
    let local = t - start
    guard local > 0 else { return }
    let y = -40 + CGFloat(local) * 1300
    if y < groundY {
        c.saveGState()
        let drop = CGMutablePath()
        drop.move(to: P(x, y - 30)); drop.addQuadCurve(to: P(x, y + 12), control: P(x + 26, y + 8))
        drop.addQuadCurve(to: P(x, y - 30), control: P(x - 26, y + 8))
        c.addPath(drop); c.setFillColor(rgb(0x9FD0EE)); c.fillPath()
        c.addPath(drop); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(4); c.strokePath()
        c.restoreGState()
    } else {
        let k = Double((y - groundY) / 1300) / 1.2
        guard k < 1 else { return }
        c.setStrokeColor(rgb(0xFFFFFF, CGFloat(1 - k))); c.setLineWidth(5)
        c.strokeEllipse(in: CGRect(x: x - CGFloat(k) * 220, y: groundY - CGFloat(k) * 50, width: CGFloat(k) * 440, height: CGFloat(k) * 100))
    }
}

func pebble(_ c: CGContext, _ p: CGPoint, _ r: CGFloat, _ colour: UInt32) {
    fillEllipse(c, circle(p, r), rgb(colour)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(4); c.strokeEllipse(in: circle(p, r))
    fillEllipse(c, circle(P(p.x - r * 0.35, p.y - r * 0.35), r * 0.3), rgb(0xFFFFFF, 0.8))
}

// MARK: - The pages

let numberWords = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight"]

func chapterPage(_ n: Int, _ title: String, _ art: String, night: Bool = false, music: Music = .morning) -> Page {
    Page(lines: [N("Chapter \(numberWords[n]). \(title).")], music: music, sfx: [Sfx(name: "sfx_whoosh", at: .page(0.1), volume: 0.4)],
         subtitles: false, lead: 0.7, tail: 1.0) { c, k, _ in
        chapterCard(c, t: k.t, number: n, title: title, art: art, night: night)
    }
}

func buildStory() -> [Page] {
    var pages: [Page] = []

    // Opening
    pages.append(Page(lines: [N("This is the story of Bubbles, a little river fish… and the friend who looked after him. That's you!")],
                      sfx: [Sfx(name: "sfx_bubble", at: .page(0.4))], lead: 1.4, tail: 1.6) { c, k, s in
        titleBackground(c, t: k.t)
        let x = lerp(-300, 960, smooth(k.t / 3.2))
        bubbles(c, s, P(x, 640 + bob(k.t)), scale: 1.3, t: k.t, mood: k.t > 3.2 ? .giggle : .normal)
        bigTitle(c, "AquaKind", at: P(960, 220), size: 150, alpha: CGFloat(step(k.t, 0.2, 1.2)))
        pill(c, "The Story of Bubbles", at: P(960, 370), size: 48, alpha: CGFloat(step(k.t, 0.8, 1.6)))
    })

    // MARK: Chapter 1: The Big Rain
    pages.append(chapterPage(1, "The Big Rain", "⛈️🌊", night: true, music: .night))

    pages.append(Page(lines: [N("One night, a huge storm came to the river. Thunder! Lightning! Splash!")], music: .night,
                      sfx: [Sfx(name: "sfx_shake", at: .page(1.6), volume: 0.7), Sfx(name: "sfx_shake", at: .page(3.4), volume: 0.7),
                            Sfx(name: "sfx_whoosh", at: .page(4.4))]) { c, k, s in
        river(c, t: k.t, RiverOptions(storm: true, flashes: [1.6, 3.4], current: 0.3)) { c in
            let mx = lerp(620, 820, k.t / k.d)
            mum(c, s, P(mx, 660 + bob(k.t)), scale: 1.0, t: k.t, mood: .worried)
            bubbles(c, s, P(mx + 300, 630 + bob(k.t, 1)), scale: 0.72, t: k.t, mood: k.t > 1.6 ? .worried : .normal)
        }
    })

    pages.append(Page(lines: [N("The rushing water carried little Bubbles far away from his home… and far away from his Mum."),
                              M("Bubbles! Where are you?"), B("Mumma!")], music: .night,
                      sfx: [Sfx(name: "sfx_whoosh", at: .page(1.0)), Sfx(name: "sfx_whoosh", at: .page(2.4)),
                            Sfx(name: "sfx_shake", at: .page(0.6), volume: 0.6)]) { c, k, s in
        river(c, t: k.t, RiverOptions(storm: true, flashes: [0.6, 5.2], current: 1)) { c in
            let a = step(k.t, 1.0, 4.6)
            let bp = lerp(P(1000, 630), P(1660, 560), a)
            let spin = a < 1 ? deg(sin(k.t * 7) * 40) : deg(sin(k.t * 2) * 6)
            mum(c, s, P(520, 660 + bob(k.t)), scale: 1.0, t: k.t, mood: .worried, look: bp, rot: talkWiggle(k, 1))
            bubbles(c, s, P(bp.x, bp.y + bob(k.t, 2)), scale: lerp(0.72, 0.42, a), t: k.t, mood: .worried, look: P(520, 660), rot: spin)
        }
    })

    pages.append(Page(lines: [N("In the morning, he was alone in a puddle. The rain had washed all his colours away."),
                              B("I'm so cold… and all my colours are gone.")], music: .night,
                      sfx: [Sfx(name: "sfx_bubble", at: .page(2.1)), Sfx(name: "sfx_bubble", at: .page(6.0))]) { c, k, s in
        puddle(c, t: k.t) { c, r in
            bubbles(c, s, P(960 + CGFloat(sin(k.t * 0.5)) * 60, 780 + bob(k.t, 0, 6)), scale: 0.75, left: sin(k.t * 0.5 + 1.57) < 0,
                    t: k.t * 0.5, mood: .sad, paint: nil, dotted: true)
        }
        raindrop(c, x: 760, start: 1.5, t: k.t, groundY: 740)
        raindrop(c, x: 1180, start: 5.4, t: k.t, groundY: 760)
    })

    pages.append(Page(lines: [N("Then YOU found him! You gave him a bowl… and you gave him his colours back!"),
                              B("Wow! My colours! Thank you, friend!")],
                      sfx: [Sfx(name: "sfx_glass", at: .page(1.2)), Sfx(name: "sfx_sparkle", at: .lineEnd(0, -2.0)),
                            Sfx(name: "sfx_yay", at: .lineEnd(0, 0.2))]) { c, k, s in
        let reveal = step(k.t, k.le(0) - 2.0, k.le(0) + 0.2)
        tankScene(c, .bowl, t: k.t) { c, _ in
            let p = P(960, 600 + bob(k.t))
            let f = FishLook(at: p, scale: 0.85, time: k.t, paint: .classic, mood: reveal > 0.95 ? .giggle : .sad,
                             blink: blinkNow(k.t, 0), rotation: talkWiggle(k, 1))
            drawFishReveal(c, f, progress: reveal)
            s.anchors["B"] = P(p.x, p.y - 90)
        }
        sparkleBurst(c, at: P(960, 600), t: k.t, start: k.le(0) + 0.2, radius: 300, count: 16)
        emoji(c, "🫶", P(960, lerp(1200, 960, step(k.t, 0.2, 1.4))), 220)
    })

    pages.append(Page(lines: [N("Bubbles needs you now. Feed him at meal times, keep his water clean, and play with him every day."),
                              B("Yum! Can we play again tomorrow?")],
                      sfx: [Sfx(name: "sfx_chomp", at: .lineStart(0, 2.0)), Sfx(name: "sfx_chomp", at: .lineStart(0, 2.8)),
                            Sfx(name: "sfx_glass", at: .lineStart(0, 4.2)), Sfx(name: "sfx_bubble", at: .lineStart(0, 6.4)),
                            Sfx(name: "sfx_yay", at: .lineEnd(1, 0.1), volume: 0.4)]) { c, k, s in
        let a0 = k.ls(0), a1 = a0 + (k.le(0) - a0) * 0.42, a2 = a0 + (k.le(0) - a0) * 0.72
        let phase = k.t < a1 ? 0 : (k.t < a2 ? 1 : 2)
        tankScene(c, .bowl, t: k.t) { c, _ in
            switch phase {
            case 0:
                for i in 0..<5 {
                    let st = a0 + 0.3 + Double(i) * 0.35
                    let y = 330 + CGFloat(max(0, k.t - st)) * 200
                    if k.t > st && y < 560 { pebble(c, P(930 + CGFloat(i % 3) * 30, y), 9, 0xB07A4A) }
                }
                bubbles(c, s, P(900, 600 + bob(k.t)), scale: 0.8, t: k.t, mood: .giggle, look: P(960, 400))
            case 1:
                bubbles(c, s, P(960 + CGFloat(sin(k.t * 1.2)) * 140, 610 + bob(k.t)), scale: 0.8, left: cos(k.t * 1.2) < 0, t: k.t)
            default:
                let ball = P(960 + CGFloat(sin(k.t * 2)) * 150, 420 + CGFloat(abs(sin(k.t * 3))) * -40)
                emoji(c, "⚽️", ball, 90, rotation: CGFloat(k.t * 3))
                bubbles(c, s, P(ball.x - 40, 600 + bob(k.t)), scale: 0.8, left: cos(k.t * 2) < 0, t: k.t, mood: .giggle, look: ball)
            }
        }
        if phase == 1 {
            let u = (k.t - a1) / (a2 - a1)
            for i in 0..<6 {
                let fade = CGFloat(1 - step(u, Double(i) / 7, Double(i) / 7 + 0.25))
                fillEllipse(c, circle(P(720 + CGFloat(i) * 90, 470 + CGFloat(i % 2) * 120), 40), rgb(0x7FA65A, 0.55 * fade))
            }
            emoji(c, "🧽", P(700 + CGFloat(u) * 520, 520 + CGFloat(sin(u * 18)) * 90), 120)
        }
        for (i, icon) in ["🍽️", "🧽", "⚽️"].enumerated() {
            let on = i == phase
            let p = P(150 + CGFloat(i) * 150, 130)
            fillEllipse(c, circle(p, on ? 64 : 50), rgb(on ? C.sunshine : C.cream))
            c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5); c.strokeEllipse(in: circle(p, on ? 64 : 50))
            emoji(c, icon, p, on ? 70 : 52)
        }
    })

    // MARK: Chapter 2: A Friend for Bubbles
    pages.append(chapterPage(2, "A Friend for Bubbles", "🐟💛🐠"))

    pages.append(Page(lines: [N("Bubbles is happy in his new home. He loves you!"), B("You're my best friend!")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(1.0), volume: 0.4)]) { c, k, s in
        tankScene(c, .small, t: k.t) { c, _ in
            let sw = loop(k.t, P(960, 520), rx: 360, ry: 90, speed: 0.55)
            bubbles(c, s, sw.pos, scale: 0.8, left: sw.left, t: k.t, mood: .giggle, rot: talkWiggle(k, 1))
            hearts(c, from: P(sw.pos.x, sw.pos.y - 60), t: k.t, start: 1.0, count: 8)
        }
    })

    pages.append(Page(lines: [N("But sometimes, he looks at the empty water and sighs."), B("I wish I had a friend…")]) { c, k, s in
        tankScene(c, .small, t: k.t) { c, _ in
            bubbles(c, s, P(720, 560 + bob(k.t, 0, 6)), scale: 0.8, t: k.t * 0.6, mood: .sad, look: P(1400, 520), rot: talkWiggle(k, 1))
        }
        thoughtBubble(c, from: P(780, 470), to: P(1220, 330), content: "🐠", pop: step(k.t, k.ls(1) - 0.2, k.ls(1) + 0.5))
    })

    pages.append(Page(lines: [N("Because you looked after him so well, your bowl grew into a small tank. There's room for a friend now!")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(1.6)), Sfx(name: "sfx_yay", at: .page(3.6))]) { c, k, s in
        let g = step(k.t, 1.6, 3.6)
        crossfade(c, g, {
            tankScene(c, .bowl, t: k.t) { c, _ in bubbles(c, s, P(960, 600 + bob(k.t)), scale: 0.8, t: k.t, mood: .normal, look: P(960, 200)) }
        }, {
            tankScene(c, .small, t: k.t) { c, _ in
                bubbles(c, s, P(960 + CGFloat(sin(k.t)) * 200 * CGFloat(g), 560 + bob(k.t)), scale: 0.8, left: cos(k.t) < 0, t: k.t, mood: .giggle)
            }
        })
        sparkleBurst(c, at: P(960, 560), t: k.t, start: 3.4, radius: 420, count: 18)
        if g > 0 && g < 1 { twinkles(c, in: CGRect(x: 400, y: 200, width: 1120, height: 640), t: k.t, count: 24) }
    })

    pages.append(Page(lines: [N("Make a new fish in Aqua Art. Pick its shape, pick what it's like, and colour it in!"),
                              F("Hi Bubbles! I'm Pip!"), B("Yay! A new friend!")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(2.4)), Sfx(name: "sfx_whoosh", at: .lineEnd(0, 0.4)),
                            Sfx(name: "sfx_yay", at: .lineStart(2, 0.2))]) { c, k, s in
        let switchAt = k.le(0) + 0.2
        let g = step(k.t, switchAt, switchAt + 0.6)
        crossfade(c, g, {
            artStudio(c, t: k.t)
            let reveal = step(k.t, 2.4, k.le(0) - 0.6)
            let p = P(960, 500)
            drawSmallFish(c, SmallFish(at: p, scale: 4.2, time: k.t, white: true))
            if reveal > 0 {
                c.saveGState(); c.addEllipse(in: circle(P(900, 520), CGFloat(reveal) * 480)); c.clip()
                drawSmallFish(c, SmallFish(at: p, scale: 4.2, time: k.t, body: C.mint, fin: C.lemon))
                c.restoreGState()
            } else {
                drawSmallFish(c, SmallFish(at: p, scale: 4.2, time: k.t, dotted: true, white: true))
            }
            if reveal > 0 && reveal < 1 {
                emoji(c, "🖌️", P(900 + CGFloat(cos(k.t * 4)) * 260, 520 + CGFloat(sin(k.t * 5)) * 160), 130)
            }
            sparkleBurst(c, at: p, t: k.t, start: k.le(0) - 0.6, radius: 380)
        }, {
            tankScene(c, .small, t: k.t) { c, _ in
                let px = lerp(260, 820, step(k.t, switchAt, switchAt + 1.6))
                pip(c, s, P(px, 560 + bob(k.t, 1)), scale: 1.4, t: k.t, rot: talkWiggle(k, 1))
                bubbles(c, s, P(1180, 540 + bob(k.t)), scale: 0.8, left: true, t: k.t, mood: k.t > k.ls(2) ? .giggle : .normal,
                        look: P(px, 560), rot: talkWiggle(k, 2))
            }
        })
    })

    // MARK: Chapter 3: Mum Comes Home
    pages.append(chapterPage(3, "Mum Comes Home", "🫧📜"))

    pages.append(Page(lines: [N("One morning, a shiny bubble floated up through the water. Inside was a tiny message!")],
                      sfx: [Sfx(name: "sfx_bubble", at: .page(0.6)), Sfx(name: "sfx_bubble", at: .page(2.0)),
                            Sfx(name: "sfx_sparkle", at: .lineEnd(0, -0.8))]) { c, k, s in
        let rise = step(k.t, 0.6, k.le(0) - 1.0)
        let bp = P(960 + CGFloat(sin(k.t * 2)) * 30, lerp(880, 400, rise))
        tankScene(c, .big, t: k.t) { c, _ in
            bubbles(c, s, P(620, 560 + bob(k.t)), scale: 0.8, t: k.t, look: bp)
            pip(c, s, P(1320, 620 + bob(k.t, 2)), scale: 1.2, left: true, t: k.t)
            let open = step(k.t, k.le(0) - 0.8, k.le(0))
            c.saveGState(); c.setAlpha(CGFloat(1 - open))
            radial(c, [rgb(0xFFFFFF, 0.9), rgb(0xBFEFFF, 0.5), rgb(0xFFB5E8, 0.2)], at: bp, radius: 95)
            c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(6); c.strokeEllipse(in: circle(bp, 95))
            c.restoreGState()
            emoji(c, "📜", bp, lerp(80, 170, open))
            sparkleBurst(c, at: bp, t: k.t, start: k.le(0) - 0.8, radius: 200)
        }
    })

    pages.append(Page(lines: [N("The message said:"),
                              M("Bubbles, it's Mum! The river is clear again, and I followed the pipes all the way to you!")]) { c, k, s in
        river(c, t: k.t, RiverOptions(pipes: true)) { c in
            let x = lerp(260, 1500, k.t / k.d)
            mum(c, s, P(x, 640 + bob(k.t)), scale: 1.0, t: k.t, mood: .giggle, rot: talkWiggle(k, 1))
            emoji(c, "💌", P(x - 200, 560 + bob(k.t, 2, 14)), 70)
        }
    })

    pages.append(Page(lines: [N("Whoosh! Mum swims into your big tank. Bubbles has never been so happy."), B("Mumma! What a hug!")],
                      sfx: [Sfx(name: "sfx_whoosh", at: .page(0.8)), Sfx(name: "sfx_yay", at: .page(3.0))]) { c, k, s in
        let inX = lerp(-260, 800, step(k.t, 0.8, 3.0))
        let hug = step(k.t, 3.0, 3.6)
        tankScene(c, .big, t: k.t) { c, _ in
            pip(c, s, P(1460, 380 + bob(k.t, 3)), scale: 1.1, left: true, t: k.t)
            let wobble = deg(sin(k.t * 6) * 4 * hug)
            mum(c, s, P(inX, 580 + bob(k.t)), scale: 1.0, t: k.t, mood: hug > 0.5 ? .giggle : .normal, rot: wobble)
            bubbles(c, s, P(lerp(1220, 1080, hug), 580 + bob(k.t, 1)), scale: 0.8, left: true, t: k.t,
                    mood: hug > 0.5 ? .giggle : .normal, look: P(inX, 580), rot: -wobble + talkWiggle(k, 1))
            hearts(c, from: P(940, 470), t: k.t, start: 3.0, count: 10, symbol: "💖")
        }
    })

    pages.append(Page(lines: [N("A big tank needs more care. New job: keep the plants tidy, so everyone has room to swim.")],
                      sfx: [Sfx(name: "sfx_chomp", at: .page(2.2), volume: 0.4), Sfx(name: "sfx_chomp", at: .page(3.4), volume: 0.4),
                            Sfx(name: "sfx_chomp", at: .page(4.6), volume: 0.4), Sfx(name: "sfx_sparkle", at: .lineEnd(0, 0.2))]) { c, k, s in
        let trim = step(k.t, 1.8, k.le(0))
        let over = 1 - trim
        tankScene(c, .big, t: k.t, TankOptions(overgrown: over)) { c, _ in
            let sw = loop(k.t, P(960, 500), rx: 500 * CGFloat(0.3 + 0.7 * trim), ry: 80, speed: 0.6)
            bubbles(c, s, sw.pos, scale: 0.75, left: sw.left, t: k.t, mood: trim > 0.8 ? .giggle : .normal)
            let sm = loop(k.t, P(960, 640), rx: 420 * CGFloat(0.3 + 0.7 * trim), ry: 60, speed: 0.5, phase: 2)
            mum(c, s, sm.pos, scale: 0.9, left: sm.left, t: k.t)
        }
        if trim > 0 && trim < 1 {
            let top = 820 - 663 * CGFloat(over)
            emoji(c, "✂️", P(lerp(250, 1650, trim), top), 110, rotation: CGFloat(sin(k.t * 12)) * 0.25)
            for i in 0..<5 {
                let lt = (k.t * 0.8 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1)
                emoji(c, "🍃", P(lerp(250, 1650, trim) - 40 * CGFloat(i), top + CGFloat(lt) * 300), 40, alpha: CGFloat(1 - lt))
            }
        }
        pill(c, "New job: tidy the plants ✂️", at: P(960, 70), size: 38, alpha: CGFloat(step(k.t, 1.0, 1.6)))
    })

    // MARK: Chapter 4: The Coral Reef
    pages.append(chapterPage(4, "The Coral Reef", "🪸🐠🐚"))

    pages.append(Page(lines: [N("Look! Your tank has become a coral reef. Bright corals, sparkly sand, and room for many friends.")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(0.6)), Sfx(name: "sfx_yay", at: .page(2.0), volume: 0.4)]) { c, k, s in
        tankScene(c, .reef, t: k.t) { c, _ in reefCrowd(c, s, k.t) }
        sparkleBurst(c, at: P(960, 500), t: k.t, start: 0.6, radius: 600, count: 22)
    })

    pages.append(Page(lines: [N("Real fish-keepers change a little of the water every week. That's your new Tank Day job!")],
                      sfx: [Sfx(name: "sfx_bubble", at: .page(1.2)), Sfx(name: "sfx_whoosh", at: .page(3.6)),
                            Sfx(name: "sfx_sparkle", at: .lineEnd(0, 0.3))]) { c, k, s in
        let level = 1 - 0.2 * step(k.t, 1.0, 3.0) + 0.2 * step(k.t, 3.8, 6.0)
        tankScene(c, .reef, t: k.t, TankOptions(waterLevel: level)) { c, _ in reefCrowd(c, s, k.t, lowWater: 1 - level) }
        let pour = step(k.t, 3.6, 4.0) * (1 - step(k.t, 6.0, 6.4))
        let bucket = P(1560, 60)
        if pour > 0 {
            c.setStrokeColor(rgb(0x9FDCF5, CGFloat(pour))); c.setLineWidth(26); c.setLineCap(.round)
            c.move(to: P(bucket.x - 50, bucket.y + 40)); c.addQuadCurve(to: P(bucket.x - 90, 300), control: P(bucket.x - 110, 120)); c.strokePath()
        }
        emoji(c, "🪣", bucket, 120, rotation: -CGFloat(pour) * 0.6)
        if k.t < 3.2 { emoji(c, "💧", P(300, 980 + CGFloat(sin(k.t * 3)) * 6), 70, alpha: CGFloat(step(k.t, 1.0, 1.4))) }
        pill(c, "Tank Day 🪣", at: P(260, 70), size: 40, alpha: CGFloat(step(k.t, 0.6, 1.2)))
    })

    pages.append(Page(lines: [N("And everyone in the reef says the same thing…"), F("Thank you!"), M("Thank you!"),
                              B("Thank you for looking after us!")],
                      sfx: [Sfx(name: "sfx_bubble", at: .lineStart(1, 0)), Sfx(name: "sfx_bubble", at: .lineStart(2, 0)),
                            Sfx(name: "sfx_yay", at: .lineEnd(3, 0.1), volume: 0.4)]) { c, k, s in
        tankScene(c, .reef, t: k.t) { c, _ in
            // They gather in a half-circle, like the chat in the game.
            let g = step(k.t, 0.2, 2.0)
            let speaker: CGPoint? = k.speaking(1) ? P(1300, 560) : (k.speaking(2) ? P(640, 560) : (k.speaking(3) ? P(960, 520) : nil))
            for i in 0..<3 {
                let home = [P(400, 680), P(1520, 680), P(1640, 460)][i]
                let from = loop(k.t, P(960, 500), rx: 600, ry: 120, speed: 0.4, phase: Double(i) * 2).pos
                friend(c, i, lerp(from, P(home.x, home.y + bob(k.t, Double(i))), g), scale: 1.0, left: home.x > 960, t: k.t)
            }
            pip(c, s, P(lerp(1500, 1300, g), 560 + bob(k.t, 2)), scale: 1.3, left: true, t: k.t, rot: talkWiggle(k, 1))
            mum(c, s, P(lerp(300, 640, g), 560 + bob(k.t)), scale: 0.95, t: k.t, mood: .giggle, look: speaker, rot: talkWiggle(k, 2))
            bubbles(c, s, P(960, lerp(760, 520, g) + bob(k.t, 1)), scale: 0.85, t: k.t, mood: k.speaking(3) ? .giggle : .normal,
                    look: k.speaking(3) ? P(960, 1200) : speaker, rot: talkWiggle(k, 3))
        }
        hearts(c, from: P(960, 420), t: k.t, start: k.le(3) - 0.2, count: 8, symbol: "💖", spread: 3)
    })

    // MARK: Chapter 5: Home to the River
    pages.append(chapterPage(5, "Home to the River", "🏞️✨"))

    pages.append(Page(lines: [N("The river is clean and sparkling. Bubbles and Mum can visit their old home!")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(0.8))]) { c, k, s in
        river(c, t: k.t) { c in
            let x = lerp(300, 1100, k.t / k.d)
            mum(c, s, P(x, 640 + bob(k.t)), scale: 1.0, t: k.t, mood: .giggle)
            bubbles(c, s, P(x + 330, 600 + bob(k.t, 1)), scale: 0.8, t: k.t, mood: .giggle)
            twinkles(c, in: CGRect(x: 0, y: riverSurface, width: W, height: 500), t: k.t, count: 26)
        }
    })

    pages.append(Page(lines: [N("All the river fish come to say hello."), F("Is this the friend who looked after you?")],
                      sfx: [Sfx(name: "sfx_whoosh", at: .page(0.6)), Sfx(name: "sfx_bubble", at: .lineStart(1, 0))]) { c, k, s in
        river(c, t: k.t) { c in
            let g = step(k.t, 0.4, 3.0)
            for i in 0..<8 {
                let fromLeft = i % 2 == 0
                let home = P(fromLeft ? 360 + CGFloat(i) * 40 : 1560 - CGFloat(i) * 40, 470 + CGFloat(i) * 60)
                let start = P(fromLeft ? -200 : W + 200, home.y)
                let p = lerp(start, home, g)
                friend(c, i, P(p.x, p.y + bob(k.t, Double(i))), scale: 1.0, left: !fromLeft, t: k.t, rot: i == 0 ? talkWiggle(k, 1) : 0)
                if i == 0 { s.anchors["F"] = P(p.x, p.y - 60) }
            }
            mum(c, s, P(820, 640 + bob(k.t)), scale: 1.0, t: k.t, mood: .giggle)
            bubbles(c, s, P(1110, 620 + bob(k.t, 1)), scale: 0.8, left: true, t: k.t, look: s.anchors["F"])
        }
    })

    pages.append(Page(lines: [B("Yes! Every single day."), N("Then he swims back home to you… because home is wherever you are.")],
                      sfx: [Sfx(name: "sfx_whoosh", at: .lineStart(1, 0.6)), Sfx(name: "sfx_sparkle", at: .lineEnd(1, -0.6))]) { c, k, s in
        let g = step(k.t, k.ls(1) + 0.2, k.ls(1) + 0.9)
        crossfade(c, g, {
            river(c, t: k.t) { c in
                for i in 0..<6 { friend(c, i, P(300 + CGFloat(i) * 260, 480 + CGFloat(i % 2) * 300 + bob(k.t, Double(i))), left: i > 2, t: k.t) }
                mum(c, s, P(760, 640 + bob(k.t)), scale: 1.0, t: k.t, mood: .giggle)
                bubbles(c, s, P(1100, 620 + bob(k.t, 1)), scale: 0.85, left: true, t: k.t, mood: .giggle, rot: talkWiggle(k, 0))
            }
        }, {
            tankScene(c, .reef, t: k.t) { c, _ in
                let x = lerp(1700, 960, step(k.t, k.ls(1) + 0.6, k.ls(1) + 3.0))
                bubbles(c, s, P(x, 520 + bob(k.t)), scale: 0.9, left: true, t: k.t, mood: .giggle, look: P(960, 1300))
                hearts(c, from: P(960, 440), t: k.t, start: k.ls(1) + 3.0, count: 6, symbol: "🏠")
                hearts(c, from: P(960, 440), t: k.t, start: k.ls(1) + 3.2, count: 6, symbol: "💛")
            }
        })
    })

    pages.append(Page(lines: [N("You are a true Fish-Keeper. Your fish will always need you, and you'll always be there.")],
                      sfx: [Sfx(name: "sfx_yay", at: .page(1.4)), Sfx(name: "sfx_sparkle", at: .page(1.2))]) { c, k, s in
        tankScene(c, .reef, t: k.t) { c, _ in reefCrowd(c, s, k.t) }
        let drop = easeOutBack(step(k.t, 0.4, 1.4))
        emoji(c, "🏅", P(960, lerp(-150, 420, drop)), 260, rotation: CGFloat(sin(k.t * 2)) * 0.08)
        sparkleBurst(c, at: P(960, 420), t: k.t, start: 1.2, radius: 330, count: 18)
        twinkles(c, in: CGRect(x: 700, y: 250, width: 520, height: 360), t: k.t, count: 10, color: C.sunshine)
        pill(c, "True Fish-Keeper ⭐️", at: P(960, 650), size: 54, alpha: CGFloat(step(k.t, 1.4, 2.0)))
    })

    // MARK: Chapter 6: The Sunken Treasure
    pages.append(chapterPage(6, "The Sunken Treasure", "🐚🗺️"))

    pages.append(Page(lines: [N("Bubbles found something stuck in a shell. An old, soggy map!"), B("Look! A treasure map!")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(2.6)), Sfx(name: "sfx_bubble", at: .page(1.6))]) { c, k, s in
        let pop = easeOutBack(step(k.t, 2.6, 3.6))
        tankScene(c, .reef, t: k.t) { c, _ in
            emoji(c, "🐚", P(1120, 800), 150, rotation: k.t < 2.6 ? CGFloat(sin(k.t * 10)) * 0.08 * CGFloat(step(k.t, 1.4, 1.6)) : 0)
            let bx = lerp(500, 920, step(k.t, 0.2, 2.2))
            bubbles(c, s, P(bx, 720 + bob(k.t)), scale: 0.8, t: k.t, mood: pop > 0.5 ? .giggle : .normal,
                    look: pop > 0.1 ? P(1120, 480) : P(1120, 800), rot: talkWiggle(k, 1))
            emoji(c, "🗺️", P(1120, lerp(780, 470, pop)), CGFloat(lerp(40, 230, pop)), alpha: CGFloat(min(1, pop * 3)),
                  rotation: CGFloat(sin(k.t * 2)) * 0.1)
            sparkleBurst(c, at: P(1120, 520), t: k.t, start: 2.8, radius: 220)
        }
    })

    pages.append(Page(lines: [N("The map shows a cross under the sand. Everyone digs with their fins. Swish, swish!")],
                      sfx: [Sfx(name: "sfx_whoosh", at: .lineEnd(0, -1.6)), Sfx(name: "sfx_whoosh", at: .lineEnd(0, -0.8)),
                            Sfx(name: "sfx_whoosh", at: .lineEnd(0, 0.3))]) { c, k, s in
        let dig = step(k.t, 1.4, 2.4)
        tankScene(c, .reef, t: k.t, TankOptions(sandDig: dig > 0 ? k.t : 0)) { c, _ in
            let wig = deg(sin(k.t * 12) * 12 * dig)
            for i in 0..<3 {
                friend(c, i, P(lerp(400 + CGFloat(i) * 500, 820 + CGFloat(i) * 140, dig), lerp(460, 720, dig) + bob(k.t, Double(i))),
                       left: i > 0, t: k.t * (1 + dig), rot: wig + deg(30) * CGFloat(dig) * (i > 0 ? -1 : 1))
            }
            mum(c, s, P(lerp(400, 780, dig), lerp(560, 690, dig)), scale: 0.85, t: k.t * (1 + dig), rot: wig + deg(25 * dig))
            bubbles(c, s, P(lerp(1400, 1120, dig), lerp(560, 690, dig)), scale: 0.75, left: true, t: k.t * (1 + dig), mood: .giggle, rot: -wig - deg(25 * dig))
        }
        // The map with its cross
        let map = CGRect(x: 60, y: 40, width: 260, height: 200)
        c.addPath(CGPath(roundedRect: map, cornerWidth: 20, cornerHeight: 20, transform: nil)); c.setFillColor(rgb(0xF6E3B4)); c.fillPath()
        c.addPath(CGPath(roundedRect: map, cornerWidth: 20, cornerHeight: 20, transform: nil)); c.setStrokeColor(rgb(C.ink)); c.setLineWidth(5); c.strokePath()
        c.setLineDash(phase: 0, lengths: [10, 10]); c.setStrokeColor(rgb(0x9A6B3A)); c.setLineWidth(5)
        c.move(to: P(90, 200)); c.addQuadCurve(to: P(250, 120), control: P(120, 80)); c.strokePath(); c.setLineDash(phase: 0, lengths: [])
        drawLabel(c, "✖", at: P(262, 120), size: 60, color: rgb(C.alertRed))
    })

    pages.append(Page(lines: [N("Treasure! But it's not gold. It's a box of shiny pebbles, one for every fish.")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(2.2)), Sfx(name: "sfx_yay", at: .page(1.0), volume: 0.4)]) { c, k, s in
        let rise = easeOutBack(step(k.t, 0.4, 1.8))
        let open = step(k.t, 2.2, 2.6)
        tankScene(c, .reef, t: k.t) { c, _ in
            let chest = P(960, lerp(900, 720, rise))
            friend(c, 0, P(560, 600 + bob(k.t)), t: k.t)
            friend(c, 1, P(1400, 620 + bob(k.t, 1)), left: true, t: k.t)
            mum(c, s, P(660, 420 + bob(k.t, 2)), scale: 0.85, t: k.t, mood: open > 0.5 ? .giggle : .normal, look: chest)
            bubbles(c, s, P(1260, 420 + bob(k.t, 3)), scale: 0.75, left: true, t: k.t, mood: open > 0.5 ? .giggle : .normal, look: chest)
            emoji(c, "🧰", chest, 190)
            let colours = [C.coral, C.mint, C.violet, C.sunshine, C.pink, C.sky]
            for i in 0..<6 {
                let a = Double(i) / 5 * .pi + .pi
                let fly = step(k.t, 2.4 + Double(i) * 0.12, 3.4 + Double(i) * 0.12)
                let p = P(chest.x + CGFloat(cos(a)) * 330 * CGFloat(fly), chest.y - 40 + CGFloat(sin(a)) * 260 * CGFloat(fly))
                if open > 0 { pebble(c, p, 22, colours[i]) }
            }
            sparkleBurst(c, at: chest, t: k.t, start: 2.2, radius: 300, count: 18)
        }
    })

    pages.append(Page(lines: [M("The best treasure is sharing."), N("So everyone gets a pebble… and one is for you!")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .lineStart(1, 1.2)), Sfx(name: "sfx_yay", at: .lineEnd(1, 0.1), volume: 0.4)]) { c, k, s in
        tankScene(c, .reef, t: k.t) { c, _ in
            let colours = [C.coral, C.mint, C.violet]
            for i in 0..<3 {
                let sw = loop(k.t, P(960, 560), rx: 560, ry: 120, speed: 0.35, phase: Double(i) * 2.1)
                friend(c, i, sw.pos, left: sw.left, t: k.t)
                pebble(c, P(sw.pos.x + (sw.left ? -60 : 60), sw.pos.y + 6), 14, colours[i])
            }
            mum(c, s, P(700, 520 + bob(k.t)), scale: 0.95, t: k.t, mood: .giggle, rot: talkWiggle(k, 0))
            pebble(c, P(800, 540 + bob(k.t)), 18, C.sunshine)
            bubbles(c, s, P(1180, 540 + bob(k.t, 1)), scale: 0.8, left: true, t: k.t, mood: .giggle, look: P(700, 520))
            pebble(c, P(1100, 556 + bob(k.t, 1)), 16, C.pink)
        }
        let fly = step(k.t, k.ls(1) + 1.2, k.le(1) + 0.6)
        if fly > 0 {
            emoji(c, "💎", P(960, lerp(560, 500, fly)), lerp(60, 420, fly), alpha: CGFloat(1 - step(fly, 0.85, 1)))
            sparkleBurst(c, at: P(960, 520), t: k.t, start: k.ls(1) + 1.2, radius: 400)
        }
    })

    // MARK: Chapter 7: Lights in the Night
    pages.append(chapterPage(7, "Lights in the Night", "🌙🪼✨", night: true, music: .night))

    pages.append(Page(lines: [N("One night, little lights float past the glass. Glowing jellyfish!")], music: .night,
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(1.0), volume: 0.4)]) { c, k, s in
        tankScene(c, .reef, t: k.t, TankOptions(night: 1)) { c, _ in
            bubbles(c, s, P(620, 640 + bob(k.t)), scale: 0.8, t: k.t, mood: .normal, look: P(1200, 400))
            mum(c, s, P(420, 720 + bob(k.t, 1)), scale: 0.85, t: k.t, look: P(1200, 400))
            pip(c, s, P(860, 760 + bob(k.t, 2)), scale: 1.1, t: k.t)
            for i in 0..<3 {
                let x = lerp(1900 + CGFloat(i) * 160, 900 + CGFloat(i) * 260, step(k.t, 0.3 + Double(i) * 0.4, k.d))
                drawJelly(c, at: P(x, 300 + CGFloat(i) * 130 + bob(k.t, Double(i), 20)), scale: 0.8, time: k.t + Double(i),
                          color: [C.violet, C.pink, C.mint][i])
            }
        }
    })

    pages.append(Page(lines: [J("We came to see the tank everyone talks about… the one with the kind friend.")], music: .night,
                      lead: 1.0) { c, k, s in
        tankScene(c, .reef, t: k.t, TankOptions(night: 1)) { c, _ in
            bubbles(c, s, P(560, 660 + bob(k.t)), scale: 0.8, t: k.t, mood: .giggle, look: P(1080, 480))
            mum(c, s, P(360, 740 + bob(k.t, 1)), scale: 0.85, t: k.t, look: P(1080, 480))
            pip(c, s, P(780, 780 + bob(k.t, 2)), scale: 1.1, t: k.t)
            drawJelly(c, at: P(1080, 500 + bob(k.t, 0, 18)), scale: 1.0, time: k.t, color: C.violet)
            drawJelly(c, at: P(1380, 340 + bob(k.t, 1, 18)), scale: 0.7, time: k.t + 1, color: C.pink)
            drawJelly(c, at: P(1500, 640 + bob(k.t, 2, 18)), scale: 0.7, time: k.t + 2, color: C.mint)
            s.anchors["J"] = P(1080, 400)
        }
    })

    pages.append(Page(lines: [N("The jellyfish teach a secret: fish need a dark, quiet night to sleep well. Just like children.")], music: .night) { c, k, s in
        let down = step(k.t, 1.5, k.d - 1)
        tankScene(c, .reef, t: k.t, TankOptions(night: 1)) { c, _ in
            let sleepy = down > 0.6
            bubbles(c, s, P(lerp(560, 760, down), lerp(620, 780, down) + bob(k.t, 0, 5)), scale: 0.8, t: k.t * 0.5, blink: sleepy)
            mum(c, s, P(lerp(380, 540, down), lerp(700, 800, down) + bob(k.t, 1, 5)), scale: 0.85, t: k.t * 0.5, blink: sleepy)
            pip(c, s, P(lerp(820, 1000, down), lerp(760, 820, down)), scale: 1.1, t: k.t * 0.5, blink: sleepy)
            drawJelly(c, at: P(1240, 420 + bob(k.t, 0, 18)), scale: 0.9, time: k.t, color: C.violet)
            drawJelly(c, at: P(1520, 560 + bob(k.t, 2, 18)), scale: 0.7, time: k.t + 2, color: C.mint)
            if sleepy { zzz(c, from: P(800, 700), t: k.t, alpha: CGFloat(step(down, 0.6, 0.8))) }
        }
        emoji(c, "😴🛏️", P(960, 140), 110, alpha: CGFloat(step(k.t, 0.8, 1.4)))
    })

    pages.append(Page(lines: [N("So at bedtime, the tank dims and everyone dreams. Bedtime is part of looking after them.")], music: .night) { c, k, s in
        tankScene(c, .reef, t: k.t, TankOptions(night: 1)) { c, _ in
            bubbles(c, s, P(760, 780 + bob(k.t, 0, 4)), scale: 0.8, t: k.t * 0.3, blink: true)
            mum(c, s, P(540, 800 + bob(k.t, 1, 4)), scale: 0.85, t: k.t * 0.3, blink: true)
            pip(c, s, P(1000, 820 + bob(k.t, 2, 3)), scale: 1.1, t: k.t * 0.3, blink: true)
            drawJelly(c, at: P(1400, 400 + bob(k.t, 0, 18)), scale: 0.7, time: k.t, color: C.violet, alpha: CGFloat(1 - step(k.t, 1, 4) * 0.6))
            zzz(c, from: P(800, 700), t: k.t)
            zzz(c, from: P(560, 720), t: k.t + 0.5)
        }
        fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(0x050A1E, CGFloat(0.35 * step(k.t, 0.5, 3))))
        thoughtBubble(c, from: P(800, 700), to: P(1100, 400), content: "🌙", pop: step(k.t, 2.0, 2.8))
        twinkles(c, in: CGRect(x: 980, y: 300, width: 260, height: 200), t: k.t, count: 6, color: C.lemon)
    })

    // MARK: Chapter 8: The Big Fish Festival
    pages.append(chapterPage(8, "The Big Fish Festival", "🎉🐟🐠🐡", music: .play))

    pages.append(Page(lines: [N("A bottle bobs into the tank with an invitation!"), F("Come to the River Fish Festival!")], music: .play,
                      sfx: [Sfx(name: "sfx_bubble", at: .page(0.8)), Sfx(name: "sfx_sparkle", at: .page(2.6))]) { c, k, s in
        let pop = easeOutBack(step(k.t, 2.6, 3.4))
        tankScene(c, .reef, t: k.t) { c, _ in
            let bx = lerp(1700, 1100, step(k.t, 0.2, 2.6))
            emoji(c, "🍾", P(bx, 180 + bob(k.t, 0, 12)), 120, rotation: deg(70) + CGFloat(sin(k.t * 2)) * 0.15)
            emoji(c, "💌", P(lerp(bx, 960, pop), lerp(200, 400, pop)), lerp(40, 200, pop), alpha: CGFloat(min(1, pop * 3)))
            sparkleBurst(c, at: P(960, 400), t: k.t, start: 3.0, radius: 260)
            pip(c, s, P(1300, 620 + bob(k.t)), scale: 1.3, left: true, t: k.t, rot: talkWiggle(k, 1))
            bubbles(c, s, P(620, 620 + bob(k.t, 1)), scale: 0.8, t: k.t, mood: pop > 0.5 ? .giggle : .normal, look: P(960, 400))
            mum(c, s, P(420, 760 + bob(k.t, 2)), scale: 0.85, t: k.t, look: P(960, 400))
        }
    })

    pages.append(Page(lines: [N("Every fish from the river is there. Music, bubbles, and a race through the reeds!")], music: .play,
                      sfx: [Sfx(name: "sfx_yay", at: .page(0.6), volume: 0.4), Sfx(name: "sfx_whoosh", at: .page(2.4)),
                            Sfx(name: "sfx_whoosh", at: .page(4.6))]) { c, k, s in
        river(c, t: k.t, RiverOptions(festival: true)) { c in
            for i in 0..<8 {
                let speed = 260 + rnd(i, 201) * 200
                let x = (CGFloat(k.t) * speed + rnd(i, 202) * W).truncatingRemainder(dividingBy: W + 300) - 150
                friend(c, i, P(x, 470 + CGFloat(i) * 60 + bob(k.t, Double(i))), scale: 0.9, t: k.t * 2)
            }
            let bx = (CGFloat(k.t) * 380 + 600).truncatingRemainder(dividingBy: W + 400) - 200
            bubbles(c, s, P(bx, 620 + bob(k.t)), scale: 0.75, t: k.t * 2, mood: .giggle)
            mum(c, s, P(bx - 300, 700 + bob(k.t, 1)), scale: 0.85, t: k.t * 2, mood: .giggle)
        }
        confetti(c, t: k.t)
        emoji(c, "🎈", P(220, 220 + bob(k.t, 0, 20)), 120); emoji(c, "🎈", P(1700, 260 + bob(k.t, 2, 20)), 110)
    })

    pages.append(Page(lines: [N("Then the river elder calls a name. Yours!"), E("For a hundred days of care… the Golden Fin!")], music: .play,
                      sfx: [Sfx(name: "sfx_sparkle", at: .lineStart(1, 2.2)), Sfx(name: "sfx_yay", at: .lineEnd(1, 0.2))]) { c, k, s in
        let medal = easeOutBack(step(k.t, k.ls(1) + 2.0, k.ls(1) + 3.0))
        river(c, t: k.t, RiverOptions(festival: true)) { c in
            for i in 0..<6 {
                friend(c, i, P(260 + CGFloat(i) * 280, 900 + CGFloat(i % 2) * 30 + bob(k.t, Double(i))), scale: 0.9, left: i > 2, t: k.t)
            }
            drawBigFish(c, FishLook(at: P(960, 610 + bob(k.t, 0, 6)), scale: 1.5, left: false, time: k.t * 0.6, paint: .elder,
                                    blink: blinkNow(k.t, 0.4), look: P(960, 1400), rotation: talkWiggle(k, 1), glow: C.sunshine))
            s.anchors["E"] = P(960, 450)
            mum(c, s, P(380, 620 + bob(k.t, 1)), scale: 0.8, t: k.t, mood: .giggle, look: P(960, 600))
            bubbles(c, s, P(1560, 620 + bob(k.t, 2)), scale: 0.7, left: true, t: k.t, mood: .giggle, look: P(960, 600))
        }
        if medal > 0 {
            radial(c, [rgb(C.sunshine, 0.6), rgb(C.sunshine, 0)], at: P(960, 820), radius: 260)
            emoji(c, "🏅", P(960, 830), CGFloat(lerp(20, 200, medal)))
            sparkleBurst(c, at: P(960, 820), t: k.t, start: k.ls(1) + 2.2, radius: 300)
            confetti(c, t: k.t, count: 60, alpha: CGFloat(step(medal, 0.5, 1)))
        }
    })

    pages.append(Page(lines: [N("Bubbles hugs you through the glass."), B("Thank you for every breakfast, every clean, every day.")],
                      sfx: [Sfx(name: "sfx_glass", at: .page(1.2)), Sfx(name: "sfx_yay", at: .lineEnd(1, 0.2), volume: 0.4)]) { c, k, s in
        let close = step(k.t, 0.2, 1.4)
        tankScene(c, .reef, t: k.t) { c, _ in
            mum(c, s, P(420, 700 + bob(k.t)), scale: 0.8, t: k.t, mood: .giggle, look: P(960, 1300))
            pip(c, s, P(1500, 720 + bob(k.t, 2)), scale: 1.1, left: true, t: k.t)
            bubbles(c, s, P(960, 560 + bob(k.t, 1, 6)), scale: lerp(0.8, 1.9, close), t: k.t, mood: .giggle, look: P(960, 1400),
                    rot: talkWiggle(k, 1))
        }
        emoji(c, "🫶", P(960, lerp(1250, 930, step(k.t, 0.6, 1.6))), 240)
        hearts(c, from: P(960, 420), t: k.t, start: 1.4, count: 14, symbol: "💛", spread: 3)
    })

    // Ending
    pages.append(Page(lines: [N("Every Good Day helps the story grow. Look after your fish… every single day.")],
                      sfx: [Sfx(name: "sfx_sparkle", at: .page(0.6))], lead: 1.0, tail: 3.0) { c, k, s in
        titleBackground(c, t: k.t)
        for i in 0..<5 {
            let x = (CGFloat(k.t) * (160 + CGFloat(i) * 30) + CGFloat(i) * 420).truncatingRemainder(dividingBy: W + 300) - 150
            friend(c, i, P(x, 520 + CGFloat(i) * 70 + bob(k.t, Double(i))), scale: 0.9, t: k.t)
        }
        mum(c, s, P(720, 640 + bob(k.t)), scale: 1.0, t: k.t, mood: .giggle)
        bubbles(c, s, P(1180, 620 + bob(k.t, 1)), scale: 1.0, left: true, t: k.t, mood: .giggle)
        bigTitle(c, "AquaKind", at: P(960, 220), size: 150, alpha: CGFloat(step(k.t, 0.2, 1.0)))
        pill(c, "Look after them. Every single day. 💛", at: P(960, 370), size: 48, alpha: CGFloat(step(k.t, 0.8, 1.4)))
    })

    return pages
}

/// Bubbles, Mum, Pip and three friends swimming around the reef.
func reefCrowd(_ c: CGContext, _ s: Stage, _ t: Double, lowWater: Double = 0) {
    let top = CGFloat(lowWater) * 500
    for i in 0..<3 {
        let sw = loop(t, P(960, 520 + top * 0.5), rx: 620, ry: 110, speed: 0.32 + Double(i) * 0.05, phase: Double(i) * 2.2)
        friend(c, i, sw.pos, scale: 0.95, left: sw.left, t: t)
    }
    let p = loop(t, P(960, 640 + top * 0.3), rx: 480, ry: 70, speed: 0.45, phase: 1)
    pip(c, s, p.pos, scale: 1.1, left: p.left, t: t)
    let m = loop(t, P(900, 560 + top * 0.4), rx: 380, ry: 80, speed: 0.4, phase: 3.5)
    mum(c, s, m.pos, scale: 0.85, left: m.left, t: t, mood: .giggle)
    let b = loop(t, P(1000, 480 + top * 0.5), rx: 420, ry: 90, speed: 0.5, phase: 0.2)
    bubbles(c, s, b.pos, scale: 0.75, left: b.left, t: t, mood: .giggle)
}

import SwiftUI

/// A cartoon hand that *acts out* what to do: it taps, slides, traces round
/// a shape or scribbles, again and again, with a fading trail behind the
/// fingertip. Children copy what they see, so this replaces most
/// "tap Next to read the next tip" moments.
///
/// All points are in the coordinate space of the view the hand is placed in
/// (usually the whole screen, from guide-target frames).
struct GestureHand: View {
    enum Motion: Equatable {
        /// Press on one spot, over and over.
        case tap(CGPoint)
        /// Tap each spot in turn (showing a row of tools).
        case hop([CGPoint])
        /// Slide back and forth between two spots (like rubbing with a sponge).
        case swipe(from: CGPoint, to: CGPoint)
        /// Press, drag from one spot to the other, lift, repeat.
        case drag(from: CGPoint, to: CGPoint)
        /// Go round the oval inside this rectangle (trace the dots).
        case trace(CGRect)
        /// A loopy free scribble inside this rectangle (draw anything).
        case scribble(CGRect)
        /// Grip a tap handle at `center` and twist it round (on: clockwise, off: back).
        case turn(center: CGPoint, radius: CGFloat, clockwise: Bool)
    }

    var motion: Motion
    var time: Double
    var size: CGFloat = 64

    var body: some View {
        let now = sample(time)
        ZStack(alignment: .topLeading) {
            // The fingertip's trail: fading dots where it just was.
            if showsTrail {
                ForEach(1..<14, id: \.self) { i in
                    let past = sample(time - Double(i) * 0.045)
                    if past.down {
                        Circle()
                            .fill(Theme.sunshine.opacity(0.75 * (1 - Double(i) / 14)))
                            .frame(width: 16 - CGFloat(i) * 0.6, height: 16 - CGFloat(i) * 0.6)
                            .position(past.point)
                    }
                }
            }
            // A ring that pops out each time the finger presses.
            if now.press > 0 {
                Circle()
                    .strokeBorder(.white, lineWidth: 4)
                    .frame(width: 24 + 46 * now.press, height: 24 + 46 * now.press)
                    .opacity(1 - now.press)
                    .position(now.point)
            }
            hand(pressed: now.down)
                .position(x: now.point.x + size * 0.28, y: now.point.y + size * 0.44)
                .opacity(now.opacity)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var showsTrail: Bool {
        switch motion {
        case .tap, .hop: false
        case .turn: true
        default: true
        }
    }

    private func hand(pressed: Bool) -> some View {
        ZStack {
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(.white)
            Image(systemName: "hand.point.up.left")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(Theme.ink)
        }
        .scaleEffect(pressed ? 0.88 : 1)
        .shadow(color: .black.opacity(pressed ? 0.25 : 0.4), radius: pressed ? 3 : 8, y: pressed ? 2 : 6)
    }

    // MARK: Where the fingertip is at a moment

    private struct Sample {
        var point: CGPoint
        /// Finger touching the screen.
        var down: Bool
        /// 0…1 just after a press (for the ring), 0 otherwise.
        var press: Double = 0
        var opacity: Double = 1
    }

    private func sample(_ t: Double) -> Sample {
        switch motion {
        case .tap(let p):
            return tapSample(at: p, t: t, period: 1.4)

        case .hop(let points):
            guard !points.isEmpty else { return Sample(point: .zero, down: false, opacity: 0) }
            let period = 0.95
            let slot = Int(floor(t / period))
            let i = ((slot % points.count) + points.count) % points.count
            let next = points[i]
            let prev = points[(i - 1 + points.count) % points.count]
            let f = t / period - floor(t / period)
            // Glide over from the last tool, then press.
            let glide = min(1, f / 0.35)
            let e = ease(glide)
            let point = CGPoint(x: prev.x + (next.x - prev.x) * e, y: prev.y + (next.y - prev.y) * e)
            let down = f > 0.45 && f < 0.62
            let press = f >= 0.45 ? min(1, (f - 0.45) / 0.45) : 0
            return Sample(point: point, down: down, press: press)

        case .swipe(let a, let b):
            // Smooth back-and-forth, finger always down.
            let f = (1 - cos(t * 2 * .pi / 1.6)) / 2
            return Sample(point: lerp(a, b, f), down: true)

        case .drag(let a, let b):
            let period = 2.2
            let f = t / period - floor(t / period)
            switch f {
            case ..<0.15: // arrive and press
                return Sample(point: a, down: f > 0.08, press: f > 0.08 ? (f - 0.08) / 0.3 : 0, opacity: min(1, f / 0.08))
            case ..<0.75: // drag
                return Sample(point: lerp(a, b, ease((f - 0.15) / 0.6)), down: true)
            default: // lift and fade
                return Sample(point: b, down: false, opacity: max(0, 1 - (f - 0.75) / 0.25))
            }

        case .trace(let r):
            // Once round the oval every 3.2 s, starting at the top.
            let a = t * 2 * .pi / 3.2 - .pi / 2
            let p = CGPoint(x: r.midX + cos(a) * r.width * 0.5, y: r.midY + sin(a) * r.height * 0.5)
            return Sample(point: p, down: true)

        case .turn(let c, let radius, let clockwise):
            // Grip at the top, twist a third of the way round, let go, come back.
            let period = 2.0
            let f = t / period - floor(t / period)
            let start = -Double.pi / 2
            let sweep = (clockwise ? 1.0 : -1.0) * Double.pi * 0.7
            let a: Double
            var down = true
            var opacity = 1.0
            switch f {
            case ..<0.15: a = start; down = f > 0.07; opacity = min(1, f / 0.07)
            case ..<0.7: a = start + sweep * ease((f - 0.15) / 0.55)
            default: a = start + sweep; down = false; opacity = max(0, 1 - (f - 0.7) / 0.3)
            }
            let p = CGPoint(x: c.x + cos(a) * radius, y: c.y + sin(a) * radius)
            return Sample(point: p, down: down, press: f > 0.07 && f < 0.4 ? (f - 0.07) / 0.33 : 0, opacity: opacity)

        case .scribble(let r):
            // A loopy figure-of-eight wandering across the page.
            let s = t * 0.9
            let p = CGPoint(x: r.midX + sin(s * 1.3) * r.width * 0.38 + sin(s * 4.1) * r.width * 0.06,
                            y: r.midY + sin(s * 2.1 + 0.6) * r.height * 0.3 + cos(s * 3.7) * r.height * 0.05)
            return Sample(point: p, down: true)
        }
    }

    private func tapSample(at p: CGPoint, t: Double, period: Double) -> Sample {
        let f = t / period - floor(t / period)
        // Hover just above, press, lift.
        let lift: CGFloat = f < 0.4 ? CGFloat(1 - f / 0.4) * 14 : 0
        let down = f > 0.4 && f < 0.6
        let press = f >= 0.4 ? min(1, (f - 0.4) / 0.5) : 0
        return Sample(point: CGPoint(x: p.x, y: p.y - lift), down: down, press: press)
    }

    private func lerp(_ a: CGPoint, _ b: CGPoint, _ f: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
    }

    private func ease(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        return c * c * (3 - 2 * c)
    }
}

#Preview(traits: .landscapeLeft) {
    TimelineView(.animation) { timeline in
        let t = timeline.date.timeIntervalSinceReferenceDate
        ZStack {
            Color(hex: 0x7FD3E8).ignoresSafeArea()
            GestureHand(motion: .swipe(from: CGPoint(x: 150, y: 200), to: CGPoint(x: 450, y: 200)), time: t)
            GestureHand(motion: .trace(CGRect(x: 550, y: 120, width: 300, height: 180)), time: t)
            GestureHand(motion: .tap(CGPoint(x: 200, y: 500)), time: t)
            GestureHand(motion: .scribble(CGRect(x: 500, y: 400, width: 400, height: 260)), time: t)
        }
    }
}

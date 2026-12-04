import CoreGraphics
import Foundation

/// How a drawn creature moves, so it feels alive rather than slid around:
/// - burst and glide: a few strong tail beats, then a coast (like real fish);
/// - smooth steering towards places it wants to visit, nose tilting up/down;
/// - turning round with a quick squash (it never moonwalks backwards);
/// - drifting nearer and further (smaller, softer and bluer when far);
/// - startles away from a tap on it, comes to look at a tap nearby;
/// - lets out a bubble now and then.
/// Tank units: x and y are 0…1 of the tank (y down), `sandTop` is where the sand starts.
nonisolated struct SwimBrain {
    struct Frame {
        var position: CGPoint
        /// 1 facing right … −1 facing left (passes through 0 while turning).
        var facing: CGFloat
        /// Nose up/down, radians (positive = nose down on screen).
        var pitch: CGFloat
        /// 0 near … 1 far.
        var depth: CGFloat
        var phase: Float
        var bodyWave: Float
        var tailSquash: Float
        var tailFlick: Float
        /// Gentle breathing scale while resting.
        var breathe: CGFloat
    }

    struct Bubble: Identifiable {
        let id: Int
        let start: CGPoint
        let born: Double
        let size: CGFloat
    }

    var sandTop: CGFloat = 0.78
    /// Creature height as a share of the tank height (for keeping it in bounds).
    var bodyHeight: CGFloat = 0.18
    /// Half the creature's length as a share of the tank width (for the mouth).
    var bodyHalfWidth: CGFloat = 0.12
    /// How fast it really moves across the tank (1 = as designed). Positions
    /// are shares of the tank, so in a long tank the same share is a much
    /// longer swim: Home slows it down to match, and gives each fish its own pace.
    var pace: CGFloat = 1

    private(set) var position = CGPoint(x: 0.5, y: 0.45)
    private var velocity = CGVector(dx: 0.05, dy: 0)
    private var heading: CGFloat = 1
    private(set) var facing: CGFloat = 1
    private var depth: CGFloat = 0.2
    private var depthTarget: CGFloat = 0.2
    private var target = CGPoint(x: 0.7, y: 0.4)
    private var targetUntil: Double = 0
    private var bursting = true
    private var modeUntil: Double = 0
    private var thrust: CGFloat = 0
    private var phase: Float = 0
    private var lastTime: Double?
    private var nextBubble: Double = 2
    private var bubbleCount = 0
    private var startledUntil: Double = 0
    private var gulpAt: Double = -10
    private var rng = SystemRandomNumberGenerator()
    private(set) var bubbles: [Bubble] = []

    /// Moves the creature on to `time` (seconds) and returns how to draw it.
    mutating func advance(to time: Double) -> Frame {
        let dt = min(1.0 / 20, max(0, time - (lastTime ?? time)))
        lastTime = time
        let fdt = CGFloat(dt)

        // Somewhere new to go.
        let toTarget = CGVector(dx: target.x - position.x, dy: target.y - position.y)
        let distance = hypot(toTarget.dx, toTarget.dy)
        if distance < 0.06 || time > targetUntil { pickTarget(time) }

        // Burst (tail beating hard) and glide (coasting), in turns.
        if time > modeUntil {
            bursting.toggle()
            modeUntil = time + (bursting ? .random(in: 0.5...1.1, using: &rng) : .random(in: 0.8...2.2, using: &rng))
        }
        let startled = time < startledUntil
        let wanted: CGFloat = startled ? 1.6 : (bursting ? 0.55 : 0.05)
        thrust += (wanted - thrust) * min(1, fdt * 5)

        // Steer smoothly towards the target.
        let dir = distance > 1e-4 ? CGVector(dx: toTarget.dx / distance, dy: toTarget.dy / distance) : .zero
        velocity.dx += dir.dx * thrust * 0.35 * fdt
        velocity.dy += dir.dy * thrust * 0.25 * fdt
        let drag = exp(-1.3 * fdt)
        velocity.dx *= drag
        velocity.dy *= drag
        let speed = hypot(velocity.dx, velocity.dy)
        let maxSpeed: CGFloat = startled ? 0.5 : 0.16
        if speed > maxSpeed {
            velocity.dx *= maxSpeed / speed
            velocity.dy *= maxSpeed / speed
        }
        position.x += velocity.dx * fdt * pace
        position.y += velocity.dy * fdt * min(1, pace * 1.4)
        keepInside()

        // Turn round when really heading the other way.
        if abs(velocity.dx) > 0.015 && (velocity.dx > 0) != (heading > 0) { heading = -heading }
        facing += (heading - facing) * min(1, fdt * 7)

        depth += (depthTarget - depth) * min(1, fdt * 0.8)

        // Tail beats faster and harder with more thrust; lazy fanning when gliding.
        let effort = Float(min(1.6, thrust + speed * 2))
        let beatsPerSecond = 0.9 + 2.6 * effort
        phase += Float(dt) * beatsPerSecond * 2 * .pi
        if phase > 1000 { phase -= 2 * .pi * 100 }

        // Nose follows the climb or dive, gently.
        let pitch = max(-0.35, min(0.35, atan2(velocity.dy, max(0.02, abs(velocity.dx))) * 0.6))

        updateBubbles(time)

        return Frame(position: position, facing: facing, pitch: pitch * (heading > 0 ? 1 : -1),
                     depth: depth, phase: phase,
                     bodyWave: 0.025 + 0.025 * effort,
                     tailSquash: 0.18 + 0.22 * min(1, effort),
                     tailFlick: 0.03 + 0.03 * min(1, effort),
                     breathe: 1 + 0.012 * CGFloat(sin(time * 2.4)) + gulp(time))
    }

    /// The front of the mouth (tank units), where food goes in.
    var mouth: CGPoint {
        CGPoint(x: position.x + heading * bodyHalfWidth * 0.9, y: position.y)
    }

    /// Food! Rush towards it (tank units). Called every frame while there is some.
    mutating func chase(_ food: CGPoint, time: Double) {
        target = CGPoint(x: min(0.94, max(0.06, food.x)), y: min(sandTop, max(0.05, food.y)))
        targetUntil = time + 1
        depthTarget = 0
        if !bursting || modeUntil < time + 0.3 {
            bursting = true
            modeUntil = time + 0.8
        }
    }

    /// Splashing back in after a leap: carry on from here.
    mutating func place(at p: CGPoint, time: Double) {
        position = clampToWater(p)
        velocity = CGVector(dx: heading * 0.04, dy: 0.02)
        target = position
        targetUntil = time + 0.5
    }

    /// Ate something: a happy little gulp.
    mutating func gulped(at time: Double) {
        gulpAt = time
    }

    private func gulp(_ time: Double) -> CGFloat {
        let t = time - gulpAt
        guard t >= 0, t < 0.35 else { return 0 }
        return 0.07 * CGFloat(sin(t / 0.35 * .pi))
    }

    /// A tap in the tank (tank units). On the creature: it darts away. Nearby: it comes to look.
    mutating func react(to point: CGPoint, time: Double) {
        let d = hypot(point.x - position.x, point.y - position.y)
        if d < max(0.1, bodyHeight * 0.8) {
            startledUntil = time + 0.9
            let away = CGPoint(x: position.x + (position.x - point.x) * 4, y: position.y + (position.y - point.y) * 3)
            target = clampToWater(away)
            targetUntil = time + 2.5
            bursting = true
            modeUntil = time + 0.9
        } else {
            target = clampToWater(point)
            targetUntil = time + 5
            depthTarget = 0
            bursting = true
            modeUntil = time + 1.2
        }
    }

    // MARK: Helpers

    private mutating func pickTarget(_ time: Double) {
        target = CGPoint(x: .random(in: 0.12...0.88, using: &rng),
                         y: .random(in: 0.12...max(0.13, sandTop - bodyHeight * 0.6), using: &rng))
        targetUntil = time + .random(in: 4...9, using: &rng)
        // Often wander to the front or the back, so the tank feels deep.
        if Int.random(in: 0..<2, using: &rng) == 0 { depthTarget = .random(in: 0...0.9, using: &rng) }
    }

    private func clampToWater(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(0.9, max(0.1, p.x)), y: min(sandTop - bodyHeight * 0.55, max(0.1, p.y)))
    }

    private mutating func keepInside() {
        let lo = CGPoint(x: 0.06, y: 0.08), hi = CGPoint(x: 0.94, y: sandTop - bodyHeight * 0.45)
        if position.x < lo.x { position.x = lo.x; velocity.dx = abs(velocity.dx) }
        if position.x > hi.x { position.x = hi.x; velocity.dx = -abs(velocity.dx) }
        if position.y < lo.y { position.y = lo.y; velocity.dy = abs(velocity.dy) * 0.5 }
        if position.y > hi.y { position.y = hi.y; velocity.dy = -abs(velocity.dy) * 0.5 }
    }

    private mutating func updateBubbles(_ time: Double) {
        bubbles.removeAll { time - $0.born > 4 }
        guard time > nextBubble else { return }
        nextBubble = time + .random(in: 2.5...6, using: &rng)
        // From the mouth: the front edge of the body.
        let mouth = CGPoint(x: position.x + heading * bodyHalfWidth * 0.95, y: position.y - bodyHeight * 0.05)
        for k in 0..<Int.random(in: 1...3, using: &rng) {
            bubbleCount += 1
            bubbles.append(Bubble(id: bubbleCount, start: mouth, born: time + Double(k) * 0.18,
                                  size: .random(in: 0.006...0.013, using: &rng)))
        }
    }
}

import SwiftUI

// The home tank, all in 2D. Every fish swims as a flat picture
// (DrawnFishLayer in TankArtLayers.swift): fish the child drew use their own
// drawing, and Bubbles (or any fish coloured from the outline) uses the 2D
// Bubbles drawing, turned into a picture by PaintedFishArt below. Food falls
// through the water in TankFoodLayer. Home and the fish talk through
// TankTracker. (There is no 3D fish any more.)

// MARK: - Talking to Home

/// What the tank tells Home every frame: where each fish is on screen, what
/// it's saying, and hearts to float up. Home reads it while it redraws.
final class TankTracker {
    struct Line {
        let text: String
        let until: Date
    }

    struct Heart {
        let point: CGPoint
        let born: Date
    }

    /// Each fish's body centre, in screen points (the tank view's space).
    var positions: [Fish.ID: CGPoint] = [:]
    /// About how big each fish looks (screen points), for finding the fish you tapped.
    var radius: [Fish.ID: CGFloat] = [:]
    var facingLeft: [Fish.ID: Bool] = [:]
    /// How much smaller it looks because it's further back (1 = at the glass).
    var depthScale: [Fish.ID: CGFloat] = [:]
    var viewSize = CGSize.zero
    /// What each fish is saying right now.
    var speech: [Fish.ID: Line] = [:]
    var hearts: [Heart] = []
    /// Food falling through the water right now (screen points), for the fish to chase.
    var food: [UUID: CGPoint] = [:]
    /// Food a fish has eaten: the food layer takes it away next frame.
    var eatenFood: Set<UUID> = []
    /// The last tap on the glass (screen points), so the fish react to it.
    var lastTap: (point: CGPoint, at: Date)?
    /// Tricks being done right now (DrawnFishLayer draws them).
    var drawnTricks: [Fish.ID: (trick: Trick, skill: Int, at: Date)] = [:]
    /// A fish was called: swim here (0…1 of the tank).
    var drawnCalls: [Fish.ID: (point: CGPoint, at: Date)] = [:]
    /// A fish out of the water until `until`, then back in at `land` (0…1 of the tank).
    var drawnLeaps: [Fish.ID: (until: Date, land: CGPoint)] = [:]

    /// A fish's body centre in the prototype's 1194 × 834 space.
    func designPoint(of id: Fish.ID?) -> CGPoint? {
        guard let id, let p = positions[id], viewSize.width > 0, viewSize.height > 0 else { return nil }
        return CGPoint(x: p.x / viewSize.width * Theme.designSize.width,
                       y: p.y / viewSize.height * Theme.designSize.height)
    }

    /// The fish under a finger (screen points), if any.
    func fish(at point: CGPoint) -> Fish.ID? {
        var best: (Fish.ID, CGFloat)?
        for (id, p) in positions {
            let d = hypot(p.x - point.x, p.y - point.y)
            let r = (radius[id] ?? 50) * 1.25 + 12
            if d < r, d < (best?.1 ?? .infinity) { best = (id, d) }
        }
        return best?.0
    }

    /// When a fish last chatted by itself (so they don't talk too much).
    private var lastChatter = Date.distantPast

    /// A fish says something. Only one speech bubble shows at a time.
    /// Chatter on its own (`interrupt: false`) is rare: never over another
    /// bubble, and at most one line every 15 seconds. Replies to the child
    /// (`interrupt: true`) always show, replacing any other bubble.
    func say(_ id: Fish.ID, _ text: String, seconds: Double = 2.6, interrupt: Bool = false) {
        let now = Date.now
        if !interrupt {
            if speech.values.contains(where: { $0.until > now }) { return }
            if now.timeIntervalSince(lastChatter) < 15 { return }
            lastChatter = now
        }
        speech = [id: Line(text: text, until: now.addingTimeInterval(seconds))]
    }

    func addHeart(at point: CGPoint) {
        hearts.removeAll { Date.now.timeIntervalSince($0.born) > 2 }
        hearts.append(Heart(point: point, born: .now))
    }
}

/// "Come here!": a fish swims to a spot by the glass, stays a moment facing
/// you, then goes back to exploring.
struct FishCall: Equatable {
    /// Which fish (nil = Bubbles).
    var fishID: Fish.ID? = nil
    /// Where the centre of its drawing box goes, in the 1194 × 834 space.
    var point: CGPoint
    var facingLeft = false
    var start = Date.now
    var duration = 1.0
    /// A happy spin (with a hop) when it gets there.
    var spin = false
    /// Every fish comes to look (something new!), not just the curious ones.
    var everyone = false
}

/// Something that happens in the tank.
struct TankEvent: Equatable, Identifiable {
    enum Kind: Equatable {
        /// Food from the jar at this x (1194 × 834 space). Leftover food
        /// nobody wants sinks to the sand.
        case food(designX: CGFloat, flakes: Int, leftover: Bool)
        /// A treat for one fish after a trick.
        case treat(Fish.ID)
        case trick(Fish.ID, Trick, skill: Int)
        /// A tap on a fish.
        case poke(Fish.ID)
        /// Loud knocking at a point, or the whole tank shook (nil).
        case startle(CGPoint?)
        /// The child is blowing bubbles here: playful fish come to play.
        case bubbles(CGPoint)
        /// Everyone comes to the glass to say hello.
        case greet
        /// A fish nuzzles the child's fingertip (a happy wiggle, no grumpiness).
        case nuzzle(Fish.ID)
        /// A fish leaps right out of the aquarium (Home draws the leap).
        case leap(Fish.ID, landing: CGPoint)
    }

    let id = UUID()
    let kind: Kind
    /// When it happened. A tank that's just been (re)built ignores old
    /// events, so coming back from another screen doesn't replay the meal.
    var at = Date.now
}

// MARK: - Bubbles as a 2D picture

/// Turns a fish coloured from the Bubbles outline into a picture, so it swims
/// exactly like a fish the child drew. Pictures are kept until the fish changes.
@MainActor
enum PaintedFishArt {
    private static var cache: [Fish.ID: (source: Fish, drawable: Fish)] = [:]

    /// The fish, with a picture to swim as (drawn fish already have one).
    static func drawable(_ fish: Fish) -> Fish {
        guard !fish.isDrawn else { return fish }
        if let hit = cache[fish.id], hit.source == fish { return hit.drawable }
        var copy = fish
        copy.art = png(for: fish)
        cache[fish.id] = (fish, copy)
        return copy
    }

    /// The 2D Bubbles drawing with the child's colours, on a clear background.
    private static func png(for fish: Fish) -> Data? {
        let stretch = fish.bodyShape.stretch
        let box = BubblesFishView.box
        let view = BubblesFishView(paint: fish.paint, strokes: fish.strokes, outlineDone: fish.hasOutline,
                                   ownOutline: fish.ownOutline ?? false, scale: 1)
            .scaleEffect(x: stretch.width, y: stretch.height)
            .frame(width: box.width * max(1, stretch.width), height: box.height * max(1, stretch.height))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.isOpaque = false
        return renderer.uiImage?.pngData()
    }
}

// MARK: - Food, in 2D

/// Food in the home tank: flakes from the jar drift down through the water
/// (the fish chase them), and leftovers lie on the sand until the net scoops
/// them. It also turns Home's tank events into what the 2D fish do.
struct TankFoodLayer: View {
    var events: [TankEvent]
    /// Leftover food lying on the sand.
    var leftovers: Int
    var night: Bool
    var fishes: [Fish]
    var size: CGSize
    var tracker: TankTracker

    @State private var stage = TankFoodStage()

    var body: some View {
        TimelineView(.animation) { timeline in
            let _ = stage.step(events: events, fishes: fishes, night: night, size: size,
                               tracker: tracker, now: timeline.date)
            Canvas { context, _ in
                // Flakes drifting down.
                for flake in stage.flakes {
                    let p = CGPoint(x: flake.x * size.width, y: flake.y * size.height)
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 3.5, width: 10, height: 7)),
                                 with: .color(Color(hex: 0xC9762E)))
                }
                // Leftovers resting on the sand (always in the same spots).
                for i in 0..<min(leftovers, 12) {
                    let x = (0.2 + 0.6 * ((sin(Double(i) * 12.9898) * 0.5) + 0.5)) * size.width
                    let y = TankFoodStage.sandLine * size.height + CGFloat(i % 3) * 3
                    context.fill(Path(ellipseIn: CGRect(x: x - 5, y: y - 3, width: 10, height: 6)),
                                 with: .color(Color(hex: 0x9C5B22)))
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What the food layer remembers between frames.
@MainActor
final class TankFoodStage {
    struct Flake {
        let id = UUID()
        var x: CGFloat
        var y: CGFloat
        /// Nobody wants it: it just sinks to the sand.
        var leftover: Bool
    }

    /// Where food settles (share of the tank's height).
    static let sandLine: CGFloat = 0.8
    private(set) var flakes: [Flake] = []
    private var handled: Set<UUID> = []
    /// Events from before this tank appeared are not replayed.
    private let born = Date.now
    private var lastStep: Date?

    func step(events: [TankEvent], fishes: [Fish], night: Bool, size: CGSize, tracker: TankTracker, now: Date) {
        guard size.width > 0, size.height > 0 else { return }
        for event in events where !handled.contains(event.id) {
            handled.insert(event.id)
            guard event.at >= born else { continue }
            run(event.kind, fishes: fishes, night: night, size: size, tracker: tracker)
        }
        // Eaten food goes away.
        if !tracker.eatenFood.isEmpty {
            flakes.removeAll { tracker.eatenFood.contains($0.id) }
            tracker.eatenFood.removeAll()
        }
        // The rest sinks slowly; at the sand it's gone (the leftovers count draws it there).
        let dt = CGFloat(min(0.1, now.timeIntervalSince(lastStep ?? now)))
        lastStep = now
        for i in flakes.indices {
            flakes[i].y += dt * 0.07
            flakes[i].x += sin(flakes[i].y * 20) * dt * 0.004
        }
        flakes.removeAll { $0.y >= Self.sandLine }
        tracker.food = Dictionary(uniqueKeysWithValues: flakes.filter { !$0.leftover }.map {
            ($0.id, CGPoint(x: $0.x * size.width, y: $0.y * size.height))
        })
    }

    private func run(_ kind: TankEvent.Kind, fishes: [Fish], night: Bool, size: CGSize, tracker: TankTracker) {
        let design = Theme.designSize
        switch kind {
        case .food(let designX, let count, let leftover):
            for i in 0..<count {
                flakes.append(Flake(x: designX / design.width + CGFloat.random(in: -0.02...0.02),
                                    y: 0.12 - CGFloat(i) * 0.015, leftover: leftover))
            }
            if leftover, let fish = fishes.randomElement() {
                tracker.say(fish.id, FishTalk.full.randomElement()!)
            }
        case .treat(let id):
            // One flake right in front of the fish.
            guard let p = tracker.positions[id] else { return }
            let ahead: CGFloat = (tracker.facingLeft[id] ?? false) ? -30 : 30
            flakes.append(Flake(x: (p.x + ahead) / size.width, y: p.y / size.height, leftover: false))
        case .trick:
            // DrawnFishLayer does the trick (Home set tracker.drawnTricks).
            SoundPlayer.shared.play(.whoosh, volume: 0.5)
        case .poke(let id):
            guard let fish = fishes.first(where: { $0.id == id }) else { return }
            if night { tracker.say(id, FishTalk.night.randomElement()!); return }
            if let p = tracker.positions[id] { tracker.addHeart(at: CGPoint(x: p.x, y: p.y - 30)) }
            tracker.say(id, FishTalk.petted(fish.traits))
        case .nuzzle(let id):
            if let p = tracker.positions[id] { tracker.addHeart(at: CGPoint(x: p.x, y: p.y - 20)) }
        case .startle(let point):
            if let point {
                tracker.lastTap = (CGPoint(x: point.x / design.width * size.width,
                                           y: point.y / design.height * size.height), .now)
            }
            let shy = fishes.first { $0.traits == .shy } ?? fishes.randomElement()
            if let shy {
                tracker.say(shy.id, (point == nil ? FishTalk.earthquake : FishTalk.tooLoud).randomElement()!,
                            interrupt: true)
            }
        case .bubbles(let point):
            guard !night else { return }
            let spot = CGPoint(x: point.x / design.width, y: point.y / design.height)
            for fish in fishes where fish.traits.comesToLook {
                tracker.drawnCalls[fish.id] = (spot, .now)
            }
        case .greet:
            guard !night else { return }
            for fish in fishes {
                tracker.drawnCalls[fish.id] = (CGPoint(x: CGFloat.random(in: 0.4...0.6),
                                                       y: CGFloat.random(in: 0.4...0.55)), .now)
            }
            if let bubbles = fishes.first(where: { $0.kind == .bubbles }) {
                tracker.say(bubbles.id, "Good to see you!", seconds: 3)
            }
        case .leap:
            // Home draws the leap (and set tracker.drawnLeaps).
            break
        }
    }
}

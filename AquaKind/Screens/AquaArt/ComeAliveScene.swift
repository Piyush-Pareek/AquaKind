import SwiftUI

/// "Let it swim!", part 1: the drawing lifts off the page, comes alive with a
/// flash and sparkles (still 2D), flips round to show off, then leaps
/// up and away, on into the aquarium (ReleaseScene).
struct ComesAliveScene: View {
    let fish: Fish
    var onDone: () -> Void

    @State private var start = Date.now
    @State private var puffed = false

    static let duration = 3.0

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(start)
                let s = geo.size.designScale * 1.9
                let centre = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2 + 30)
                let lifted = Self.lift(t)
                let puff = Self.puff(t)
                let jump = Self.jump(t)

                ZStack {
                    // The painting screen dims behind the fish.
                    Theme.ink.opacity(0.55 * min(1, t / 0.4))

                    // A soft white flash as the fish puffs up.
                    Circle()
                        .fill(.white)
                        .frame(width: 520 * s / 1.9, height: 520 * s / 1.9)
                        .scaleEffect(0.6 + 0.6 * puff)
                        .opacity(0.65 * sin(.pi * puff))
                        .position(centre)

                    sparkles(t: t, centre: centre, s: s)

                    // The flat drawing, lifting off the page…
                    BubblesFishView(paint: fish.paint, strokes: fish.strokes, outlineDone: true,
                                    ownOutline: fish.ownOutline ?? false, scale: s)
                        .scaleEffect(x: fish.bodyShape.stretch.width, y: fish.bodyShape.stretch.height)
                        .scaleEffect(1 + 0.12 * lifted)
                        .rotationEffect(.degrees(-4 * lifted))
                        .shadow(color: .black.opacity(0.35 * lifted), radius: 18 * lifted, y: 14 * lifted)
                        .opacity(1 - puff)
                        .position(x: centre.x, y: centre.y - 24 * lifted)

                    // …comes alive as the swimming 2D fish. It flips round at 1.1 s.
                    FishPictureView(fish: fish, scale: s, spin: start.addingTimeInterval(1.1))
                        .scaleEffect(Self.pop(t) * (1 - 0.5 * jump))
                        .opacity(puff * (1 - max(0, jump - 0.7) / 0.3))
                        .position(x: centre.x + 140 * jump,
                                  y: centre.y - 24 + 70 * sin(.pi * min(1, jump * 2)) * (1 - jump) - 900 * jump * jump)

                    if t > 1.0 && t < 2.6 {
                        TalkingBubble(line: StoryLine(text: "Look at me! I'm REAL now!", feeling: .excited))
                            .frame(maxWidth: 380)
                            .position(x: centre.x + 250 * s / 1.9, y: centre.y - 270 * s / 1.9)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .sensoryFeedback(.success, trigger: puffed)
        .accessibilityElement()
        .accessibilityLabel("\(fish.name) comes alive and leaps into the aquarium")
        .task {
            start = .now
            try? await Task.sleep(for: .seconds(0.6))
            puffed = true
            try? await Task.sleep(for: .seconds(Self.duration - 0.6))
            onDone()
        }
    }

    // MARK: Sparkles

    /// A ring of sparkles bursting out as the fish puffs up.
    private func sparkles(t: Double, centre: CGPoint, s: CGFloat) -> some View {
        let q = min(1, max(0, (t - 0.55) / 0.85))
        return ZStack {
            ForEach(0..<14, id: \.self) { i in
                let angle = Double(i) / 14 * 2 * .pi + 0.2
                let distance = (60 + 380 * q) * s / 1.9
                Image(systemName: i.isMultiple(of: 3) ? "star.fill" : "sparkle")
                    .font(.system(size: i.isMultiple(of: 2) ? 30 : 22, weight: .bold))
                    .foregroundStyle(i.isMultiple(of: 2) ? Theme.sunshine : .white)
                    .rotationEffect(.degrees(q * 180))
                    .position(x: centre.x + cos(angle) * distance, y: centre.y + sin(angle) * distance)
            }
        }
        .opacity(q > 0 ? 1 - q : 0)
    }

    // MARK: Timing (each 0…1, with smooth ease in and out)

    private static func ease(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        return c * c * (3 - 2 * c)
    }

    /// Lifting off the page: 0 – 0.5 s.
    static func lift(_ t: Double) -> Double { ease(t / 0.5) }

    /// Coming alive: 0.5 – 0.9 s.
    static func puff(_ t: Double) -> Double { ease((t - 0.5) / 0.4) }

    /// The living fish pops a little bigger as it appears, then settles.
    static func pop(_ t: Double) -> Double {
        let p = min(1, max(0, (t - 0.5) / 0.5))
        return 1.12 + 0.18 * sin(.pi * p)
    }

    /// The leap up and away: 2.4 – 3.0 s.
    static func jump(_ t: Double) -> Double { ease((t - 2.4) / 0.6) }
}

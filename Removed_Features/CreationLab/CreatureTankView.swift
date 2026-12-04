import SwiftUI

/// Keeps the swim brain between frames (the TimelineView redraws every frame).
@MainActor
final class SwimSimulation {
    var brain = SwimBrain()
    let start = Date().timeIntervalSinceReferenceDate
    var bornAt: Double = 0

    /// Seconds since this tank opened (small numbers keep the shaders smooth).
    func clock(_ date: Date) -> Double { date.timeIntervalSinceReferenceDate - start }
}

/// The child's drawn creature, alive in the tank: it swims with a real tail
/// swish, glides, turns, drifts near and far, blows bubbles, darts away
/// when tapped and comes to look when you tap the water.
struct CreatureTankView: View {
    let cutout: CreatureCutout
    var onClose: () -> Void

    @State private var sim = SwimSimulation()
    @State private var image: Image?

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let time = sim.clock(timeline.date)
                let size = geo.size
                let fishH = min(size.width * 0.3 / cutout.aspect, size.height * 0.3)
                let fishW = fishH * cutout.aspect
                let _ = configure(size: size, fishW: fishW, fishH: fishH)
                let frame = sim.brain.advance(to: time)

                ZStack {
                    TankBackdrop(style: .decorated, time: time)
                    sandShadow(frame, size: size, fishW: fishW, fishH: fishH)
                    bubbles(time: time, size: size)
                    if let image {
                        creature(image, frame: frame, time: time, size: size, fishW: fishW, fishH: fishH)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { point in
                    sim.brain.react(to: CGPoint(x: point.x / size.width, y: point.y / size.height),
                                    time: sim.clock(.now))
                }
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) { controls }
        .statusBarHidden()
        .onAppear {
            if image == nil, let cg = cutout.image.makeCGImage() {
                image = Image(decorative: cg, scale: 1)
            }
            sim.bornAt = sim.clock(.now)
        }
    }

    private func configure(size: CGSize, fishW: CGFloat, fishH: CGFloat) {
        sim.brain.bodyHeight = fishH / max(1, size.height)
        sim.brain.bodyHalfWidth = fishW / 2 / max(1, size.width)
        sim.brain.sandTop = 662 / Theme.designSize.height
    }

    // MARK: The creature

    @ViewBuilder
    private func creature(_ image: Image, frame f: SwimBrain.Frame, time: Double, size: CGSize,
                          fishW: CGFloat, fishH: CGFloat) -> some View {
        // Pops in with a little overshoot when it first comes alive.
        let age = max(0, time - sim.bornAt)
        let grow = min(1, age / 0.7)
        let pop = grow < 1 ? 1 - pow(1 - grow, 3) * cos(grow * 7) : 1
        let scale = (1 - 0.32 * f.depth) * CGFloat(max(0.01, pop))
        // While turning, the body looks thinner side-on and a touch shorter.
        let turnSquash = 1 - 0.12 * (1 - abs(f.facing))
        let pad = max(fishW, fishH) * 0.3
        let point = CGPoint(x: f.position.x * size.width, y: f.position.y * size.height)

        image
            .resizable()
            .interpolation(.high)
            .frame(width: fishW, height: fishH)
            // Soft light from above and shade below, so it reads as a body, not a sticker.
            .overlay {
                LinearGradient(stops: [
                    .init(color: .white.opacity(0.32), location: 0),
                    .init(color: .white.opacity(0), location: 0.42),
                    .init(color: .black.opacity(0), location: 0.58),
                    .init(color: .black.opacity(0.24), location: 1),
                ], startPoint: .top, endPoint: .bottom)
                .mask { image.resizable() }
            }
            .padding(pad)
            .colorEffect(ShaderLibrary.aquaCaustics(.float(time), .float2(point.x, point.y), .float(0.32)))
            .distortionEffect(
                ShaderLibrary.aquaSwim(.float4(pad, pad, fishW, fishH), .float(f.phase), .float(f.bodyWave),
                                       .float(cutout.tailRoot), .float(f.tailSquash), .float(f.tailFlick)),
                maxSampleOffset: CGSize(width: fishW * 0.4, height: fishH * 0.3))
            .scaleEffect(x: f.facing * f.breathe * scale, y: f.breathe * scale * turnSquash)
            .rotationEffect(.radians(f.pitch))
            .saturation(1 - 0.3 * f.depth)
            .blur(radius: f.depth * 1.6)
            .shadow(color: .black.opacity(0.16 * (1 - f.depth)), radius: 8, y: 10)
            .position(point)
            .accessibilityLabel("Your creature, swimming")
    }

    /// A soft shadow on the sand that's darker when the creature swims low.
    private func sandShadow(_ f: SwimBrain.Frame, size: CGSize, fishW: CGFloat, fishH: CGFloat) -> some View {
        let sandY = sim.brain.sandTop * size.height
        let height = max(0, sandY - f.position.y * size.height)
        let closeness = max(0, 1 - height / (size.height * 0.6))
        let scale = 1 - 0.32 * f.depth
        return Ellipse()
            .fill(.black.opacity(0.22 * closeness * (1 - f.depth * 0.5)))
            .frame(width: fishW * 0.75 * scale * (0.7 + 0.3 * closeness), height: fishH * 0.16 * scale)
            .blur(radius: 6)
            .position(x: f.position.x * size.width, y: sandY + 14)
            .allowsHitTesting(false)
    }

    private func bubbles(time: Double, size: CGSize) -> some View {
        ZStack {
            ForEach(sim.brain.bubbles) { b in
                let age = time - b.born
                if age >= 0 {
                    let r = b.size * size.width * (1 + CGFloat(age) * 0.15)
                    Circle()
                        .stroke(.white.opacity(0.85 * max(0, 1 - age / 4)), lineWidth: 2)
                        .background(Circle().fill(.white.opacity(0.15)))
                        .frame(width: r * 2, height: r * 2)
                        .position(x: (b.start.x + 0.008 * CGFloat(sin(age * 4 + Double(b.id)))) * size.width,
                                  y: (b.start.y - CGFloat(age) * 0.09) * size.height)
                }
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 12) {
            Button("Back to drawing", action: onClose).buttonStyle(.chunkySecondary)
            Button("See it again!") { sim.bornAt = sim.clock(.now) }.buttonStyle(.chunky)
            Text("Tap the water: it comes to look. Tap it: it darts away!")
                .font(Theme.font(16, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(.white.opacity(0.8)))
        }
        .padding(24)
    }
}

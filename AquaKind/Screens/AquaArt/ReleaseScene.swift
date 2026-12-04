import SwiftUI

/// "Let it swim!": the screen slides to the real aquarium on its table, the
/// freshly painted fish leaps in with a splash, explores its new home, and
/// the camera dives into the water, which becomes the home tank.
struct ReleaseScene: View {
    let fish: Fish
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(GameState.self) private var game

    /// The tank the child built: its shape, sand, hills and rock.
    private var look: TankLook { game.data.tankLook }
    @State private var start: Date?
    @State private var diving = false

    /// Everything below is laid out in the prototype's 1194 × 834 space.
    private static let tank = CGRect(x: 197, y: 170, width: 800, height: 500)
    private static let waterTop: CGFloat = 230
    private static let entry = CGPoint(x: 470, y: 230)
    static let duration: Double = 6.2
    private static let splashAt: Double = 1.45

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.designScale
            TimelineView(.animation(paused: start == nil)) { timeline in
                let elapsed = start.map { timeline.date.timeIntervalSince($0) } ?? 0
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    room(size: geo.size)
                    tankView(size: geo.size, t: t)
                    splash(size: geo.size, elapsed: elapsed, s: s)
                    fishView(size: geo.size, elapsed: elapsed, t: t, s: s)
                    glassFront(size: geo.size)
                    caption(elapsed: elapsed)
                        .position(geo.size.fromDesign(597, 92))
                }
                // The dive: zoom into the water until it fills the screen.
                .scaleEffect(diving ? 3.2 : 1, anchor: UnitPoint(x: 597 / 1194, y: 470 / 834))
                .overlay(Theme.waterTop.opacity(diving ? 1 : 0))
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(fish.name) jumps into the aquarium and swims around")
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            try? await Task.sleep(for: .seconds(0.8))
            onDone()
            return
        }
        start = .now
        try? await Task.sleep(for: .seconds(Self.duration - 0.9))
        withAnimation(.easeIn(duration: 0.9)) { diving = true }
        try? await Task.sleep(for: .seconds(0.95))
        onDone()
    }

    // MARK: Room and tank

    private func room(size: CGSize) -> some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 1194, y: size.height / 834)
            context.fill(Path(CGRect(x: 0, y: 0, width: 1194, height: 834)), with: .color(Color(hex: 0xFFF1D6)))
            // Soft wallpaper stripes
            for x in stride(from: 0, through: 1194, by: 60) {
                context.fill(Path(CGRect(x: CGFloat(x), y: 0, width: 26, height: 700)), with: .color(Color(hex: 0xFFE7BD).opacity(0.6)))
            }
            // Table
            let top = CGRect(x: 120, y: 668, width: 954, height: 36)
            context.fill(Path(roundedRect: top, cornerRadius: 10), with: .color(Color(hex: 0xC98B4E)))
            context.stroke(Path(roundedRect: top, cornerRadius: 10), with: .color(Theme.ink), lineWidth: Theme.outline)
            for x in [180.0, 974.0] {
                let leg = CGRect(x: x, y: 704, width: 40, height: 130)
                context.fill(Path(leg), with: .color(Color(hex: 0xA86F3B)))
                context.stroke(Path(leg), with: .color(Theme.ink), lineWidth: Theme.outline)
            }
        }
    }

    private func tankView(size: CGSize, t: Double) -> some View {
        let frame = Self.tank
        let origin = size.fromDesign(frame.minX, frame.minY)
        let far = size.fromDesign(frame.maxX, frame.maxY)
        let w = far.x - origin.x, h = far.y - origin.y
        let air = (Self.waterTop - frame.minY) / frame.height * h
        return ZStack(alignment: .top) {
            GeometryReader { geo in
                ZStack {
                    TankBackdrop(style: .plain, time: t, sand: look.sand.color, sandShape: look.sandShape)
                    PlantsLayer(plants: game.data.plants.filter(\.isInTank), size: geo.size, time: t)
                    if let rock = look.starterRock { StarterRockLayer(rock: rock, size: geo.size, sandShape: look.sandShape) }
                }
            }
            .padding(.top, air)
            Color.white.opacity(0.35).frame(height: air)
        }
        .frame(width: w, height: h)
        // The child's own tank shape: bowl, classic or wide.
        .clipShape(TankOutline(kind: look.shape))
        .position(x: origin.x + w / 2, y: origin.y + h / 2)
    }

    /// Glass shine and frame, drawn over the fish so it looks *inside* the tank.
    private func glassFront(size: CGSize) -> some View {
        let frame = Self.tank
        let origin = size.fromDesign(frame.minX, frame.minY)
        let far = size.fromDesign(frame.maxX, frame.maxY)
        let w = far.x - origin.x, h = far.y - origin.y
        return ZStack {
            Canvas { context, size in
                for (x, width) in [(0.08, 0.05), (0.16, 0.02), (0.78, 0.04)] {
                    var streak = Path()
                    streak.addLines([
                        CGPoint(x: size.width * x, y: 0), CGPoint(x: size.width * (x + width), y: 0),
                        CGPoint(x: size.width * (x + width - 0.06), y: size.height), CGPoint(x: size.width * (x - 0.06), y: size.height),
                    ])
                    context.fill(streak, with: .color(.white.opacity(0.18)))
                }
            }
            .clipShape(TankOutline(kind: look.shape))
            TankOutline(kind: look.shape)
                .stroke(Theme.ink, lineWidth: 6)
            // Rim
            RoundedRectangle(cornerRadius: 6)
                .fill(Theme.ink)
                .frame(width: look.shape == .round ? w * 0.76 : w, height: 14)
                .frame(maxHeight: .infinity, alignment: .top)
                .offset(y: -4)
        }
        .frame(width: w, height: h)
        .position(x: origin.x + w / 2, y: origin.y + h / 2)
        .allowsHitTesting(false)
    }

    // MARK: The fish's journey

    private func fishView(size: CGSize, elapsed: Double, t: Double, s: CGFloat) -> some View {
        let pose = Self.pose(at: elapsed)
        // A happy flip as the caption says the fish loves its new home.
        let spinAt = start.map { $0.addingTimeInterval(4.4) } ?? .distantPast
        return FishPictureView(fish: fish, scale: 0.55 * s, facingLeft: pose.facing < 0, spin: spinAt)
            .rotationEffect(.degrees(pose.angle))
            .position(size.fromDesign(pose.point.x, pose.point.y))
    }

    struct Pose {
        var point: CGPoint
        var angle: Double
        var facing: CGFloat
    }

    /// Where the fish is at a moment in the scene. A smooth path through
    /// hand-placed points: leap, dive, explore the rocks, plants and coral.
    static func pose(at time: Double) -> Pose {
        // (time, x, y, angle in degrees)
        let keys: [(Double, CGFloat, CGFloat, Double)] = [
            (0.0, 90, 120, -35),     // in the air, top-left
            (0.8, 330, 70, -5),      // top of the leap
            (1.45, 470, 230, 50),    // splash!
            (2.0, 560, 380, 15),     // diving down
            (2.8, 800, 470, 0),      // past the big rock
            (3.3, 860, 400, -15),    // turning around
            (4.1, 640, 520, 5),      // over the coral
            (4.9, 360, 420, -5),     // by the plant
            (5.4, 420, 380, 0),      // turning back
            (6.2, 600, 420, 0),      // centre, ready to dive in with the camera
        ]
        guard time > keys[0].0 else { return Pose(point: CGPoint(x: keys[0].1, y: keys[0].2), angle: keys[0].3, facing: 1) }
        let i = keys.lastIndex { $0.0 <= time } ?? 0
        guard i < keys.count - 1 else {
            let last = keys[keys.count - 1]
            return Pose(point: CGPoint(x: last.1, y: last.2), angle: last.3, facing: 1)
        }
        let a = keys[i], b = keys[i + 1]
        let p = (time - a.0) / (b.0 - a.0)
        let e = p * p * (3 - 2 * p) // ease in-out
        let x = a.1 + (b.1 - a.1) * e
        let y = a.2 + (b.2 - a.2) * e
        // Face the way we're swimming.
        let facing: CGFloat = b.1 < a.1 - 5 ? -1 : 1
        let angle = (a.3 + (b.3 - a.3) * e) * Double(facing)
        return Pose(point: CGPoint(x: x, y: y), angle: angle, facing: facing)
    }

    // MARK: Splash and caption

    @ViewBuilder
    private func splash(size: CGSize, elapsed: Double, s: CGFloat) -> some View {
        let p = (elapsed - Self.splashAt) / 1.1
        if p > 0, p < 1 {
            let center = size.fromDesign(Self.entry.x, Self.entry.y)
            ZStack {
                ForEach(0..<2) { ring in
                    Ellipse()
                        .stroke(.white, lineWidth: 4)
                        .frame(width: (60 + 220 * p * (ring == 0 ? 1 : 0.6)) * s, height: (16 + 40 * p) * s)
                        .opacity(1 - p)
                }
                ForEach(0..<7) { i in
                    let angle = Double(i) / 6 * .pi
                    let spread = 120 * p * s
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().stroke(Theme.ink, lineWidth: 2))
                        .frame(width: 14 * s, height: 14 * s)
                        .offset(x: -cos(angle) * spread, y: -sin(angle) * spread * 1.4 + 160 * p * p * s)
                        .opacity(1 - p)
                }
            }
            .position(center)
        }
    }

    private func caption(elapsed: Double) -> some View {
        let text = elapsed < Self.splashAt ? "Jump, \(fish.name)!" : elapsed < 4.4 ? "Splash! Welcome home, \(fish.name)!" : "\(fish.name) loves the new home!"
        return Text(text)
            .font(Theme.font(28))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 26)
            .padding(.vertical, 10)
            .background(Capsule().fill(Theme.cream))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
            .background(Capsule().fill(Theme.ink).offset(y: 5))
            .animation(.spring(duration: 0.3), value: text)
    }
}

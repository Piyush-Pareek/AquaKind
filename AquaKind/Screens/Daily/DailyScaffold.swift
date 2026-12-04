import SwiftUI

/// The screens you open from the tank (Food, Aqua Care, Missions,
/// Inventory, Scrapbook, Profile).
enum HomeScreen: String, Identifiable {
    case feed, care, inventory, missions, scrapbook, profile, story, dive
    var id: String { rawValue }
}

/// The same frame for every daily screen: water background, a back button,
/// a title, and the stars counter.
struct DailyScaffold<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    /// The stars counter (off where stars have no part, like the Scrapbook).
    var showCoins = true
    /// A room behind (wall and floor) instead of water: for screens that show
    /// the aquarium itself, so there aren't two tanks on screen.
    var room = false
    @ViewBuilder var content: Content

    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            if room {
                RoomBackdrop().ignoresSafeArea()
            } else {
                // The child's own aquarium, live, behind the page.
                LiveTankBackdrop().ignoresSafeArea()
            }
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    Button { dismiss() } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 22, weight: .heavy))
                            .frame(width: 56, height: 56)
                            .background(Circle().fill(Theme.cream))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                            .background(Circle().fill(Theme.ink).offset(y: 5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to the tank")
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(Theme.font(34))
                        if let subtitle {
                            Text(subtitle).font(Theme.font(17, .bold)).foregroundStyle(Theme.ink.opacity(0.75))
                        }
                    }
                    Spacer()
                    if showCoins {
                        StatusPill(value: game.data.stars, label: "stars") { StarIcon() }
                    }
                }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
        .statusBarHidden()
        .animation(.spring(duration: 0.4), value: game.data.stars)
    }
}

/// A "well done" card: what was done, a real fish fact, and the stars earned.
struct DoneBanner: View {
    let title: String
    let fact: String
    var reward: Int = 0
    var actions: [(String, () -> Void)] = []

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 54, weight: .bold))
                .foregroundStyle(Theme.leaf)
            Text(title).font(Theme.font(30))
            Text("Fish Fact: \(fact)")
                .font(Theme.font(17, .bold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            if reward > 0 {
                HStack(spacing: 6) {
                    StarIcon().frame(width: 30, height: 30)
                    Text("+\(reward) stars").font(Theme.font(22))
                }
            }
            if !actions.isEmpty {
                HStack(spacing: 12) {
                    ForEach(Array(actions.enumerated()), id: \.offset) { i, action in
                        if i == actions.count - 1 {
                            Button(action.0, action: action.1).buttonStyle(.chunky)
                        } else {
                            Button(action.0, action: action.1).buttonStyle(.chunkySecondary)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(28)
        .chunkyCard(cornerRadius: 30, shadow: 8)
        .transition(.scale(scale: 0.85).combined(with: .opacity))
    }
}

/// The inside of a real aquarium for the care screens: water, swaying
/// plants at the back, an air stone bubbling, the child's sand, and a
/// glass front with shine on it.
struct WaterWindow<Content: View>: View {
    var cloudy = 0.0
    /// The sand the child picked for their real tank.
    var sand: Color = Theme.sand
    /// Seconds, for the plants (0 keeps them still).
    var time: Double = 0
    /// What's really in the child's tank, so it looks the same here.
    var decor: [Decor] = []
    var plants: [Plant] = []
    /// The rock picked when building the tank (drawn the same everywhere).
    var rock: StarterRock? = nil
    @ViewBuilder var content: (CGSize) -> Content

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Theme.waterTop, Theme.waterMid, Theme.waterDeep], startPoint: .top, endPoint: .bottom)
                PlantsLayer(plants: plants, size: geo.size, time: time)

                // Cloudy water when the tank needs cleaning.
                Color(hex: 0x9C8B5A).opacity(cloudy * 0.35)
                // The sand.
                VStack {
                    Spacer()
                    Ellipse()
                        .fill(sand)
                        .frame(width: geo.size.width * 1.3, height: geo.size.height * 0.26)
                        .offset(y: geo.size.height * 0.1)
                }
                // The rock and decorations stand on the sand (drawn after it, on its top).
                if let rock { StarterRockLayer(rock: rock, size: geo.size, sandTop: 0.85) }
                DecorLayer(decor: decor.filter { $0.kind != rock?.decor }, size: geo.size, sandTop: 0.87)
                content(geo.size)
                // The glass front: a couple of soft shine streaks.
                GlassShine().allowsHitTesting(false)
            }
            // The sand is drawn wider than the tank: keep the box its real size.
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink, lineWidth: 6))
            // Black frame strips top and bottom, like a real aquarium.
            .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 12) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.ink).frame(height: 12) }
        }
    }
}

/// Shine on the aquarium glass.
private struct GlassShine: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            Path { p in
                p.move(to: CGPoint(x: w * 0.08, y: 0))
                p.addLine(to: CGPoint(x: w * 0.16, y: 0))
                p.addLine(to: CGPoint(x: w * 0.04, y: h))
                p.addLine(to: CGPoint(x: -w * 0.04, y: h))
                p.closeSubpath()
                p.move(to: CGPoint(x: w * 0.2, y: 0))
                p.addLine(to: CGPoint(x: w * 0.23, y: 0))
                p.addLine(to: CGPoint(x: w * 0.11, y: h))
                p.addLine(to: CGPoint(x: w * 0.08, y: h))
                p.closeSubpath()
            }
            .fill(.white.opacity(0.14))
        }
    }
}

/// The aquarium's lid with its light, and the wooden stand under it.
struct AquariumLid: View {
    var width: CGFloat
    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2B3A4E))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.ink, lineWidth: 4))
            Capsule().fill(Color(hex: 0xFFF6C8)).frame(width: width * 0.5, height: 6).offset(y: -4)
                .shadow(color: Color(hex: 0xFFF6C8), radius: 8)
        }
        .frame(width: width, height: 28)
    }
}

struct AquariumStand: View {
    var width: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0xC98A5B))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink, lineWidth: 4))
                .frame(height: 18)
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0xA86B3E))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.ink, lineWidth: 3))
                        .overlay(Circle().fill(Theme.ink).frame(width: 8, height: 8))
                }
            }
            .frame(height: 30)
            .padding(.horizontal, 10)
        }
        .frame(width: width)
    }
}

/// A cosy room: a wall and a wooden floor, so the aquarium stands somewhere.
struct RoomBackdrop: View {
    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                LinearGradient(colors: [Color(hex: 0xFFF1DC), Color(hex: 0xF6DDBA)], startPoint: .top, endPoint: .bottom)
                    .frame(height: geo.size.height * 0.8)
                Rectangle().fill(Theme.ink).frame(height: 5)
                LinearGradient(colors: [Color(hex: 0xC98A5B), Color(hex: 0xA86B3E)], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

/// The child's own aquarium, alive: their sand and hills, rock, plants,
/// decorations and drawings, and every fish swimming about (in 2D, so it's
/// light enough to sit behind a page).
struct LiveTankBackdrop: View {
    @Environment(GameState.self) private var game

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let look = game.data.tankLook
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    TankBackdrop(style: .plain, time: t, sand: look.sand.color, sandShape: look.sandShape,
                                 aquariumWalls: true)
                    PlantsLayer(plants: game.data.plants.filter(\.isInTank), size: size, time: t)
                    DecorLayer(decor: game.data.decor.filter { $0.kind != look.starterRock?.decor }, size: size)
                    if let rock = look.starterRock { StarterRockLayer(rock: rock, size: size, sandShape: look.sandShape) }
                    TankArtLayer(art: game.data.art, size: size, time: t)
                    // Outline fish swim slow loops round the tank.
                    ForEach(Array(game.modelFishInTank.prefix(6).enumerated()), id: \.element.id) { i, fish in
                        let p = Self.swim(i, t: t)
                        let ahead = Self.swim(i, t: t + 0.1)
                        FishPortrait(fish: fish, width: 120 * size.designScale * (1 - 0.3 * p.depth))
                            .scaleEffect(x: ahead.x < p.x ? -1 : 1)
                            .rotationEffect(.degrees(sin(t * 2 + Double(i)) * 3))
                            .opacity(1 - 0.25 * p.depth)
                            .position(x: p.x * size.width, y: p.y * size.height)
                    }
                }
            }
            // Drawn fish swim as their own pictures.
            .overlay {
                if !game.drawnFishInTank.isEmpty {
                    DrawnFishLayer(fishes: game.drawnFishInTank, size: size)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A gentle figure-of-eight for each fish: x, y (0…1) and how far back (0…1).
    private static func swim(_ i: Int, t: Double) -> (x: CGFloat, y: CGFloat, depth: CGFloat) {
        let speed = 0.09 + Double(i % 3) * 0.02
        let a = t * speed + Double(i) * 1.7
        return (CGFloat(0.5 + 0.38 * sin(a)),
                CGFloat(0.42 + 0.16 * sin(a * 2 + Double(i))),
                CGFloat(0.5 + 0.5 * sin(a * 0.7 + Double(i))))
    }
}

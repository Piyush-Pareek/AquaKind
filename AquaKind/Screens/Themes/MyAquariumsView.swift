import SwiftUI

/// Profile → 🐠 My Aquariums: every aquarium the child has, one per page.
/// Slide left and right with a finger; the big green ✓ puts that aquarium on
/// Home. My Tank is always first, then theme aquariums, newest first.
/// (Swiping only looks; the ✓ opens, so there's no switching by accident.)
struct MyAquariumsView: View {
    /// An aquarium was opened: it's on Home now.
    var onOpen: () -> Void

    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var page = TankSave.homeID

    var body: some View {
        let tanks = game.allTanks
        ZStack {
            LinearGradient(colors: [Color(hex: 0x16324F), Color(hex: 0x0B1D30)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            TabView(selection: $page) {
                ForEach(tanks) { tank in
                    pageView(tank).tag(tank.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: tanks.count > 1 ? .always : .never))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 56, label: "Close") { dismiss() }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(28)
        }
        .statusBarHidden()
        // Opens on the aquarium that's on Home now.
        .onAppear { page = game.data.activeTank }
    }

    private func pageView(_ tank: TankSave) -> some View {
        let isCurrent = tank.id == game.data.activeTank
        return VStack(spacing: 22) {
            TimelineView(.animation) { timeline in
                MiniAquarium(tank: tank, time: timeline.date.timeIntervalSinceReferenceDate)
            }
            .frame(width: 780, height: 450)
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(.white, lineWidth: 8))
            .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
            .accessibilityHidden(true)
            // ⭐ Its theme stamp, once earned (story played + one thing made).
            .overlay(alignment: .topTrailing) {
                if game.stampEarned(tank), let theme = tank.theme, let year = tank.year {
                    ThemeStampBadge(theme: theme, year: year, size: 120)
                        .offset(x: 30, y: -30)
                }
            }

            VStack(spacing: 4) {
                Text("\(tank.emoji)  \(tank.title)")
                    .font(Theme.font(34, .heavy))
                    .foregroundStyle(.white)
                if isCurrent {
                    Text("On Home now")
                        .font(Theme.font(16, .bold))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }

            GlossyCircleButton(symbol: "checkmark", tint: Color(hex: 0x4CC15A), size: 84, label: "Open \(tank.title)") {
                SoundPlayer.shared.play(.bubble, volume: 0.6)
                game.switchTank(to: tank.id)
                onOpen()
                dismiss()
            }
        }
        .padding(.bottom, 50)
    }
}

/// A small live aquarium for the My Aquariums pages: its water, sand and
/// theme look, with its fish swimming to and fro.
struct MiniAquarium: View {
    let tank: TankSave
    let time: Double

    var body: some View {
        GeometryReader { geo in
            ZStack {
                TankBackdrop(style: .plain, time: time, sand: tank.look.sand.color, sandShape: tank.look.sandShape)
                if let theme = tank.theme {
                    ThemeWaterLayer(theme: theme)
                }
                let fish = Array(tank.fish.filter(\.isInTank).prefix(12))
                ForEach(Array(fish.enumerated()), id: \.element.id) { i, one in
                    let speed = 0.05 + Double(i % 4) * 0.012
                    let phase = (time * speed + Double(i) * 0.37).truncatingRemainder(dividingBy: 2)
                    let goingRight = phase < 1
                    let along = goingRight ? phase : 2 - phase
                    let x = geo.size.width * (0.12 + 0.76 * along)
                    let lane = Double((i * 37) % 10) / 10
                    let y = geo.size.height * (0.2 + 0.45 * lane) + sin(time * 1.3 + Double(i)) * 8
                    FishPortrait(fish: one, width: 96)
                        .scaleEffect(x: goingRight ? 1 : -1, y: 1)
                        .position(x: x, y: y)
                }
                // The plants and decorations, as little pictures along the sand.
                HStack(spacing: 18) {
                    ForEach(0..<min(8, things), id: \.self) { i in
                        Text(i < tank.plants.count + tank.art.filter({ $0.category == .plant }).count ? "🌿" : "🪨")
                            .font(.system(size: 34))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 18)
                if tank.isEmpty {
                    Text("Empty, ready for you to fill!")
                        .font(Theme.font(24, .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }
            }
        }
    }

    private var things: Int {
        tank.plants.count + tank.decor.filter(\.inTank).count + tank.art.filter(\.inTank).count
    }
}

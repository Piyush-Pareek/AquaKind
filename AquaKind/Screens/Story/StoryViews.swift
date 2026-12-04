import SwiftUI

/// A part of the story, page by page, like a picture book: a big
/// picture, words that type themselves, rain or sunshine, and the child's
/// own fish on the pages about them. Tap to turn the page.
struct StoryScene: View {
    let chapter: StoryChapter
    var onDone: () -> Void

    @Environment(GameState.self) private var game
    @State private var page = 0
    @State private var pageStart = Date.now

    var body: some View {
        let current = chapter.pages[page]
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(pageStart)
            ZStack {
                background(current.scene, time: timeline.date.timeIntervalSinceReferenceDate)
                    .ignoresSafeArea()

                VStack(spacing: 24) {
                    Text(chapter.title.uppercased())
                        .font(Theme.font(18, .heavy))
                        .tracking(2)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.ink.opacity(0.75)))

                    Spacer(minLength: 0)

                    // The picture: emoji art, gently bobbing, with the child's fish.
                    HStack(spacing: 30) {
                        Text(current.art)
                            .font(.system(size: 110))
                            .scaleEffect(min(1, 0.6 + t * 1.2))
                            .offset(y: sin(timeline.date.timeIntervalSinceReferenceDate * 1.5) * 8)
                        if current.showFish {
                            ForEach(Array(game.fishInTank.prefix(3).enumerated()), id: \.element.id) { i, fish in
                                FishPortrait(fish: fish, width: i == 0 ? 220 : 150)
                                    .offset(y: sin(timeline.date.timeIntervalSinceReferenceDate * 2 + Double(i)) * 10)
                                    .opacity(min(1, t * 2))
                            }
                        }
                    }

                    Spacer(minLength: 0)

                    // The words, typing themselves.
                    let shown = min(current.text.count, Int(t * 38))
                    SpeechBubble(text: current.text, fontSize: 28, visibleCount: shown)
                        .frame(maxWidth: 820)

                    HStack {
                        // Page dots.
                        HStack(spacing: 8) {
                            ForEach(0..<chapter.pages.count, id: \.self) { i in
                                Circle().fill(i == page ? Theme.sunshine : .white.opacity(0.6)).frame(width: 12, height: 12)
                            }
                        }
                        Spacer()
                        Button(page == chapter.pages.count - 1 ? "Let's go!" : "Next") { next(shown < current.text.count) }
                            .buttonStyle(.chunky)
                    }
                    .frame(maxWidth: 820)
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 30)
            }
            .contentShape(Rectangle())
            .onTapGesture { next(Int(t * 38) < current.text.count) }
        }
        .statusBarHidden()
        .onAppear { SoundPlayer.shared.play(.sparkle) }
    }

    /// The first tap finishes the words; the next turns the page.
    private func next(_ stillTyping: Bool) {
        if stillTyping {
            pageStart = .now.addingTimeInterval(-60)
            return
        }
        if page < chapter.pages.count - 1 {
            // No cross-fade: the words of two pages would overlap.
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { page += 1 }
            pageStart = .now
            SoundPlayer.shared.play(.bubble, volume: 0.5)
        } else {
            onDone()
        }
    }

    @ViewBuilder
    private func background(_ scene: StoryChapter.Scene, time: Double) -> some View {
        switch scene {
        case .stormyNight:
            ZStack {
                LinearGradient(colors: [Color(hex: 0x1B2340), Color(hex: 0x2E4A6B)], startPoint: .top, endPoint: .bottom)
                // Lightning, now and then.
                Color.white.opacity(time.truncatingRemainder(dividingBy: 5) < 0.12 ? 0.5 : 0)
                RainLayer(time: time)
            }
        case .puddle:
            ZStack {
                LinearGradient(colors: [Color(hex: 0x9FB8C8), Color(hex: 0x6F8FA3)], startPoint: .top, endPoint: .bottom)
                Ellipse().fill(Color(hex: 0x4F7A93).opacity(0.6)).frame(width: 900, height: 200).offset(y: 220)
            }
        case .tank:
            // The child's own tank: their sand, plants and decorations.
            GeometryReader { geo in
                ZStack {
                    TankBackdrop(style: .decorated, time: time, sand: game.data.tankLook.sand.color)
                    PlantsLayer(plants: game.data.plants.filter(\.isInTank), size: geo.size, time: time)
                    DecorLayer(decor: game.data.decor, size: geo.size)
                    TankArtLayer(art: game.data.art, size: geo.size, time: time)
                }
            }
        case .night:
            ZStack {
                LinearGradient(colors: [Color(hex: 0x0B1A3A), Color(hex: 0x1E3A5F)], startPoint: .top, endPoint: .bottom)
                NightGlowLayer(time: time)
            }
        case .sunnyRiver:
            ZStack {
                LinearGradient(colors: [Color(hex: 0xBFEFFF), Color(hex: 0x7FD4E8), Color(hex: 0x3FA7C9)], startPoint: .top, endPoint: .bottom)
                Circle().fill(Theme.lemon).frame(width: 160).offset(x: 380, y: -260).blur(radius: 2)
            }
        case .reef:
            ZStack {
                TankBackdrop(style: .decorated, time: time, sand: game.data.tankLook.sand.color)
                Text("🪸  🐚     🪸   ⭐️   🪸").font(.system(size: 70)).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 30)
            }
        }
    }
}

/// Falling rain for the stormy pages.
private struct RainLayer: View {
    let time: Double

    var body: some View {
        Canvas { context, size in
            for i in 0..<90 {
                let seed = Double(i) * 37.13
                let x = (seed * 13).truncatingRemainder(dividingBy: size.width)
                let speed = 500 + (seed.truncatingRemainder(dividingBy: 300))
                let y = (time * speed + seed * 7).truncatingRemainder(dividingBy: size.height + 60) - 30
                var p = Path()
                p.move(to: CGPoint(x: x, y: y))
                p.addLine(to: CGPoint(x: x - 6, y: y + 26))
                context.stroke(p, with: .color(.white.opacity(0.5)), lineWidth: 2)
            }
        }
        .allowsHitTesting(false)
    }
}

/// The Story Book: every part of Bubbles' story, to read any time.
struct StoryBook: View {
    @Environment(GameState.self) private var game
    @State private var reading: StoryChapter?

    var body: some View {
        DailyScaffold(title: "My story", subtitle: "Bubbles' story, to read any time") {
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(StoryChapter.all) { chapter in row(chapter) }
                }
                .padding(4)
            }
        }
        .fullScreenCover(item: $reading) { chapter in
            StoryScene(chapter: chapter) { reading = nil }
        }
    }

    private func row(_ chapter: StoryChapter) -> some View {
        // Every part of the story is there to read: no numbers, no locks.
        HStack(spacing: 18) {
            Text(chapter.pages[0].art)
                .font(.system(size: 46))
                .frame(width: 120)
            Text(chapter.title).font(Theme.font(23))
            Spacer()
            Button("Read") { reading = chapter }.buttonStyle(.chunky)
        }
        .padding(.horizontal, 20)
        .frame(height: 100)
        .chunkyCard(cornerRadius: 24, shadow: 5)
    }
}

/// Tiny lights drifting in the dark (the story's night pages).
struct NightGlowLayer: View {
    var time: Double

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                for i in 0..<26 {
                    let seed = Double(i) * 12.9898
                    let baseX = (sin(seed) * 0.5 + 0.5) * size.width
                    let baseY = size.height * (0.35 + (cos(seed * 1.7) * 0.5 + 0.5) * 0.55)
                    let x = baseX + sin(time * 0.4 + seed) * 30
                    let y = baseY + cos(time * 0.3 + seed) * 18
                    let pulse = 0.5 + 0.5 * sin(time * 2 + seed)
                    let r = 4 + pulse * 4
                    let colour = i % 3 == 0 ? Color(hex: 0x9CF6FF) : i % 3 == 1 ? Color(hex: 0xFFE27A) : Color(hex: 0xC9B8FF)
                    context.fill(Path(ellipseIn: CGRect(x: x - r * 3, y: y - r * 3, width: r * 6, height: r * 6)),
                                 with: .color(colour.opacity(0.18 * pulse)))
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(colour.opacity(0.9)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

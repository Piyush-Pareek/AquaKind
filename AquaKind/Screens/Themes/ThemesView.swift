import SwiftUI

/// 🎉 Themes: what's open now, and what's coming up in the next 2 months.
/// Tap a bubble and the theme's own invitation card opens, with ▶ Play (its
/// story) and 🔨 Build (its fresh aquarium).
///
/// Nothing here is ever pushed: no pop-ups, no religion labels, no order of
/// "importance". The calendar decides the order. (docs/Festival_Tanks_Concept.md)
struct ThemesView: View {
    /// Build (or Open) was tapped: the theme's aquarium is now on Home.
    /// `draw` is true for a brand-new aquarium (go straight to drawing).
    var onBuilt: (_ draw: Bool) -> Void

    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var card: ThemeDay?
    @State private var playing: ThemeDay?
    /// Build was tapped before the story was ever watched: the story plays
    /// first (with Skip), then the aquarium is built.
    @State private var buildAfterStory: ThemeDay?

    var body: some View {
        let today = game.themeToday
        let open = ThemeDay.openNow(on: today)
        let coming = ThemeDay.comingUp(on: today)
        ZStack {
            LinearGradient(colors: [Color(hex: 0x9FE3F0), Color(hex: 0x3A9CC9), Color(hex: 0x1F6E9E)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            DriftingMotifs(motifs: ["🫧", "✨", "🫧", "🎉", "🫧"], count: 14, opacity: 0.22)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    RibbonTitle(text: "Themes")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 34)
                    section("Open now") {
                        if open.isEmpty {
                            note("Nothing is open today. Look what's coming up!")
                        } else {
                            grid(open) { theme in
                                ThemeBubble(theme: theme, isOpen: true, caption: nil) { card = theme }
                            }
                        }
                    }
                    if !coming.isEmpty {
                        section("Coming up") {
                            grid(coming) { theme in
                                let days = theme.daysUntilOpen(on: today) ?? 0
                                ThemeBubble(theme: theme, isOpen: false,
                                            caption: days == 1 ? "1 day" : "\(days) days") { card = theme }
                            }
                        }
                    }
                }
                .padding(.horizontal, 60)
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)

            GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 56, label: "Close") { dismiss() }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(28)

            if let card {
                ThemeInviteCard(theme: card,
                                onPlay: { playing = card },
                                onBuild: { build(card) },
                                onClose: { self.card = nil })
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.spring(duration: 0.3), value: card)
        .statusBarHidden()
        .fullScreenCover(item: $playing, onDismiss: {
            guard let theme = buildAfterStory else { return }
            buildAfterStory = nil
            finishBuild(theme)
        }) { theme in
            // Started by Build: the last button says Build (the aquarium comes next).
            let forBuild = buildAfterStory?.id == theme.id
            ThemeStoryView(theme: theme,
                           doneTitle: forBuild ? "Build" : "Done",
                           doneSymbol: forBuild ? "hammer.fill" : "checkmark") {
                game.markThemeStoryPlayed(theme.id)
                playing = nil
            }
        }
        .onAppear { game.markThemesSeen() }
    }

    private func build(_ theme: ThemeDay) {
        if game.builtTank(theme) == nil, !game.data.themeStoriesPlayed.contains(theme.id) {
            buildAfterStory = theme
            playing = theme
            return
        }
        finishBuild(theme)
    }

    private func finishBuild(_ theme: ThemeDay) {
        let isNew = game.builtTank(theme) == nil
        guard game.buildThemeTank(theme) else { return }
        SoundPlayer.shared.play(.bubble, volume: 0.6)
        onBuilt(isNew)
        dismiss()
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(Theme.font(28, .heavy))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 2)
            content()
        }
    }

    private func grid<Item: View>(_ themes: [ThemeDay], @ViewBuilder item: @escaping (ThemeDay) -> Item) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 170), spacing: 22)], alignment: .leading, spacing: 26) {
            ForEach(themes) { item($0) }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Theme.font(20, .bold))
            .foregroundStyle(.white.opacity(0.85))
    }
}

/// A theme's round glossy bubble: its picture, its name, and (coming up) a day count.
struct ThemeBubble: View {
    let theme: ThemeDay
    let isOpen: Bool
    let caption: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    GlossyBlob(shape: Circle(), tint: Color(hex: theme.colours.first ?? 0x8FD3FF))
                    Text(theme.emoji).font(.system(size: 58))
                }
                .frame(width: 118, height: 118)
                .saturation(isOpen ? 1 : 0.55)
                .opacity(isOpen ? 1 : 0.85)
                Text(theme.name)
                    .font(Theme.font(18, .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                if let caption {
                    Text(caption)
                        .font(Theme.font(15, .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Capsule().fill(.white.opacity(0.9)))
                }
            }
            .frame(width: 150)
        }
        .buttonStyle(SquishStyle())
        .accessibilityLabel(caption.map { "\(theme.name), opens in \($0)" } ?? "\(theme.name), open now")
    }
}

/// Little pictures drifting slowly upwards (Themes screen, theme aquariums, stories).
struct DriftingMotifs: View {
    let motifs: [String]
    var count = 10
    var opacity = 0.3
    var size: CGFloat = 40

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<count, id: \.self) { i in
                        let seed = Double(i) * 0.618
                        let speed = 0.018 + 0.012 * (seed.truncatingRemainder(dividingBy: 1))
                        let rise = (t * speed + seed).truncatingRemainder(dividingBy: 1)
                        let x = geo.size.width * (0.05 + 0.9 * (seed * 1.37).truncatingRemainder(dividingBy: 1))
                            + sin(t * 0.6 + seed * 6) * 18
                        let y = geo.size.height * (1.1 - 1.2 * rise)
                        Text(motifs.isEmpty ? "✨" : motifs[i % motifs.count])
                            .font(.system(size: size * (0.75 + 0.5 * (seed * 2.1).truncatingRemainder(dividingBy: 1))))
                            .rotationEffect(.degrees(sin(t * 0.8 + seed * 4) * 12))
                            .position(x: x, y: y)
                    }
                }
                .opacity(opacity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A theme aquarium's own look over the water: a soft tint and its little
/// pictures drifting up (diyas for Diwali, snowflakes for Winter…).
struct ThemeWaterLayer: View {
    let theme: ThemeDay

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: theme.water).opacity(0.42), Color(hex: theme.water).opacity(0.08)],
                           startPoint: .top, endPoint: .bottom)
            // Themes with something falling (snow for Christmas) draw it in
            // ThemeMomentLayer instead: snow doesn't drift up.
            if theme.creative?.falling == nil {
                DriftingMotifs(motifs: theme.motifs, count: 12, opacity: 0.32, size: 42)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview(traits: .landscapeLeft) {
    ThemesView { _ in }.environment(GameState(store: .inMemory()))
}

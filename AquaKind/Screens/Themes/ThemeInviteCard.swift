import SwiftUI

/// A theme's own invitation card, like the cards every Indian family gets for
/// a festival: its border, its greeting, the child's name, the date, and two
/// buttons, ▶ Play (the story) and 🔨 Build (the aquarium).
/// An invitation can be accepted or simply closed: nothing is pushed.
struct ThemeInviteCard: View {
    let theme: ThemeDay
    var onPlay: () -> Void
    var onBuild: () -> Void
    var onClose: () -> Void

    @Environment(GameState.self) private var game
    @State private var unfolded = false
    /// Reads the card aloud the first time it's opened; 🔊 stops or replays it.
    @State private var narrator = ThemeNarrator()

    var body: some View {
        let today = game.themeToday
        let ink = Color(hex: theme.ink)
        ZStack {
            Color.black.opacity(unfolded ? 0.35 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: close)

            VStack(spacing: 14) {
                Text("\(theme.emoji)  \(theme.greeting)")
                    .font(.system(size: 26, weight: .semibold, design: .serif).italic())
                    .foregroundStyle(ink.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)

                Text(invitee)
                    .font(Theme.font(24, .bold))
                    .foregroundStyle(ink.opacity(0.8))
                Text(theme.name.uppercased())
                    .font(.system(size: 50, weight: .black, design: .serif))
                    .tracking(4)
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text(theme.line)
                    .font(Theme.font(20, .bold))
                    .foregroundStyle(ink.opacity(0.75))
                    .multilineTextAlignment(.center)

                Text(theme.dateText(on: today))
                    .font(Theme.font(20, .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(Capsule().fill(ink))
                    .padding(.top, 4)

                HStack(spacing: 22) {
                    GlossyPillButton(title: "Play", symbol: "play.fill", tint: Color(hex: 0x5B8DEF), height: 66) {
                        narrator.stop()
                        onPlay()
                    }
                        .accessibilityLabel("Play the \(theme.name) story")
                    buildButton(today: today)
                }
                .padding(.top, 12)
                .padding(.bottom, 6)
            }
            .padding(.horizontal, 46)
            .padding(.vertical, 40)
            .frame(width: 620)
            .background(cardPaper)
            .overlay(alignment: .topTrailing) {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 48, label: "Close", action: close)
                    .offset(x: 16, y: -16)
            }
            .overlay(alignment: .topLeading) {
                GlossyCircleButton(symbol: "speaker.wave.2.fill", tint: Color(hex: 0x5B8DEF), size: 44,
                                   label: "Read the card aloud, or stop") {
                    if narrator.isSpeaking { narrator.stop() } else { readAloud() }
                }
                .offset(x: -14, y: -14)
            }
            .shadow(color: .black.opacity(0.3), radius: 24, y: 12)
            // It unfolds like a card opening.
            .rotation3DEffect(.degrees(unfolded ? 0 : -75), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
            .scaleEffect(unfolded ? 1 : 0.85)
            .opacity(unfolded ? 1 : 0)
        }
        .onAppear {
            SoundPlayer.shared.play(.bubble, volume: 0.5)
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) { unfolded = true }
            // Read aloud the first time only (young readers); 🔊 any time after.
            let key = "themes.inviteHeard.\(theme.id)"
            if !UserDefaults.standard.bool(forKey: key) {
                UserDefaults.standard.set(true, forKey: key)
                Task {
                    try? await Task.sleep(for: .seconds(0.7))
                    readAloud()
                }
            }
        }
        .onDisappear { narrator.stop() }
    }

    /// "Aarav, you're invited to Christmas. Merry Christmas!"
    private func readAloud() {
        let greeting = theme.greeting.hasSuffix("!") ? theme.greeting : theme.greeting + "!"
        narrator.say("\(invitee) \(theme.name). \(greeting)")
    }

    private func build() {
        narrator.stop()
        onBuild()
    }

    /// "Aarav, you're invited to" (or just "You're invited to").
    private var invitee: String {
        game.childName.isEmpty ? "You're invited to" : "\(game.childName), you're invited to"
    }

    /// 🔨 Build while it's open; Open if this year's aquarium is already built;
    /// otherwise when it opens.
    @ViewBuilder
    private func buildButton(today: Date) -> some View {
        if theme.isOpen(on: today) {
            if game.builtTank(theme) != nil {
                GlossyPillButton(title: "Open", symbol: "arrow.right", height: 66, action: build)
                    .accessibilityLabel("Open my \(theme.name) aquarium")
            } else {
                GlossyPillButton(title: "Build", symbol: "hammer.fill", height: 66, action: build)
                    .accessibilityLabel("Build a \(theme.name) aquarium")
            }
        } else {
            let days = theme.daysUntilOpen(on: today) ?? 0
            Text(days == 1 ? "Opens tomorrow" : "Opens in \(days) days")
                .font(Theme.font(20, .heavy))
                .foregroundStyle(Color(hex: theme.ink).opacity(0.7))
                .padding(.horizontal, 22)
                .frame(height: 66)
                .background(Capsule().strokeBorder(Color(hex: theme.ink).opacity(0.35), style: StrokeStyle(lineWidth: 3, dash: [8, 6])))
        }
    }

    /// The paper: the theme's colour, a double border in its ink, and its
    /// little pictures all round the edge.
    private var cardPaper: some View {
        let ink = Color(hex: theme.ink)
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        return shape
            .fill(Color(hex: theme.paper))
            .overlay(shape.strokeBorder(ink.opacity(0.85), lineWidth: 5).padding(10))
            .overlay(shape.strokeBorder(ink.opacity(0.35), lineWidth: 2).padding(20))
            .overlay(alignment: .top) { motifRow.offset(y: -2) }
            .overlay(alignment: .bottom) { motifRow.offset(y: 2) }
            .overlay(alignment: .leading) { motifColumn.offset(x: -2) }
            .overlay(alignment: .trailing) { motifColumn.offset(x: 2) }
    }

    private var motifRow: some View {
        HStack(spacing: 0) {
            ForEach(0..<9, id: \.self) { i in
                Text(theme.motifs.isEmpty ? "✦" : theme.motifs[i % theme.motifs.count])
                    .font(.system(size: 26))
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 30)
        .accessibilityHidden(true)
    }

    private var motifColumn: some View {
        VStack(spacing: 0) {
            ForEach(0..<5, id: \.self) { i in
                Text(theme.motifs.isEmpty ? "✦" : theme.motifs[(i + 2) % theme.motifs.count])
                    .font(.system(size: 24))
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(.vertical, 60)
        .accessibilityHidden(true)
    }

    private func close() {
        narrator.stop()
        withAnimation(.easeIn(duration: 0.2)) { unfolded = false }
        Task {
            try? await Task.sleep(for: .seconds(0.2))
            onClose()
        }
    }
}

#Preview(traits: .landscapeLeft) {
    ThemeInviteCard(theme: .diwali, onPlay: {}, onBuild: {}, onClose: {})
        .environment(GameState(store: .inMemory()))
}

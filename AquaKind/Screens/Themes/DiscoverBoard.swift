import SwiftUI

/// Discover & Build (docs/Theme_Discover.md §2): the theme aquarium's own
/// "What shall we make?". Every real thing of the theme, in three rows
/// (creatures swim, plants grow, decorations sit), a ✓ on the ones made, and
/// "3 of 10 made". Tap one: its card, with one true fact and a question.
struct DiscoverBoard: View {
    let theme: ThemeDay
    let discovery: ThemeDiscovery
    /// "Make my own": draw this thing.
    var onMake: (Discovery) -> Void
    /// "Draw anything else": the usual Fish / Plant / Decor choice.
    var onAnything: () -> Void
    var onClose: () -> Void

    @Environment(GameState.self) private var game
    @State private var shown = false
    @State private var open: Discovery?

    var body: some View {
        let made = game.madeCount(discovery)
        let total = discovery.things.count
        ZStack {
            Color.black.opacity(shown ? 0.3 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: close)

            VStack(spacing: 14) {
                RibbonTitle(text: "\(theme.emoji)  \(discovery.title)")
                    .padding(.top, -30)
                progress(made: made, total: total)
                ForEach([ArtCategory.fish, .plant, .decor]) { kind in
                    row(kind)
                }
                Button(action: onAnything) {
                    Label("Draw anything else", systemImage: "pencil.and.scribble")
                        .font(Theme.font(17, .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 20)
                        .frame(height: 46)
                        .background(Capsule().fill(.white))
                        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.25), lineWidth: 2))
                }
                .buttonStyle(SquishStyle())
                .padding(.top, 4)
            }
            .padding(.horizontal, 34)
            .padding(.top, 20)
            .padding(.bottom, 24)
            .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(Color(hex: 0xFBFAF6)))
            .overlay(RoundedRectangle(cornerRadius: 40, style: .continuous)
                .strokeBorder(Color(hex: theme.colours.first ?? 0x8FD3FF), lineWidth: 8))
            .overlay(alignment: .topTrailing) {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 48, label: "Close", action: close)
                    .offset(x: 16, y: -16)
            }
            .shadow(color: .black.opacity(0.25), radius: 20, y: 10)
            .scaleEffect(shown ? 1 : 0.6)
            .opacity(shown ? 1 : 0)

            if let open {
                DiscoveryCard(thing: open, made: game.hasMade(open),
                              onMake: { onMake(open) },
                              onClose: { self.open = nil })
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .animation(.spring(duration: 0.3), value: open)
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { shown = true }
        }
    }

    private func progress(made: Int, total: Int) -> some View {
        HStack(spacing: 8) {
            if made >= total {
                Text(discovery.allDone)
                    .font(Theme.font(19, .heavy))
                    .foregroundStyle(Theme.leafDark)
            } else {
                Image(systemName: "star.fill").foregroundStyle(Theme.sunshine)
                Text("\(made) of \(total) made")
                    .font(Theme.font(18, .heavy))
                    .foregroundStyle(Theme.ink.opacity(0.75))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ kind: ArtCategory) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(kind.discoverEmoji)  \(kind.discoverTitle)")
                .font(Theme.font(17, .heavy))
                .foregroundStyle(Theme.ink.opacity(0.7))
            HStack(alignment: .top, spacing: 12) {
                ForEach(discovery.things(of: kind)) { thing in
                    thingButton(thing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func thingButton(_ thing: Discovery) -> some View {
        let made = game.hasMade(thing)
        return Button {
            SoundPlayer.shared.play(.bubble, volume: 0.5)
            open = thing
        } label: {
            VStack(spacing: 4) {
                Text(thing.picture)
                    .font(.system(size: 40))
                    .frame(width: 72, height: 72)
                    .background(Circle().fill(made ? Theme.mint.opacity(0.45) : Color(hex: 0xEAF6FF)))
                    .overlay(Circle().strokeBorder(made ? Theme.leaf : Color(hex: 0xBFE3FF), lineWidth: 3))
                    .overlay(alignment: .topTrailing) {
                        if made {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.white, Theme.leaf)
                                .offset(x: 4, y: -4)
                        }
                    }
                Text(thing.name.capitalisedFirst)
                    .font(Theme.font(13, .heavy))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(width: 100, height: 34, alignment: .top)
            }
        }
        .buttonStyle(SquishStyle())
        .accessibilityLabel("\(thing.name)\(made ? ", made" : "")")
    }

    private func close() {
        withAnimation(.easeIn(duration: 0.18)) { shown = false }
        Task {
            try? await Task.sleep(for: .seconds(0.18))
            onClose()
        }
    }
}

/// One thing's card: a big picture, its name, one true fact (read aloud),
/// a question that asks the child to choose, and "Make my own".
struct DiscoveryCard: View {
    let thing: Discovery
    let made: Bool
    var onMake: () -> Void
    var onClose: () -> Void

    @State private var narrator = ThemeNarrator()

    private var becomes: String {
        switch thing.kind {
        case .fish: "🐾 It will swim in your aquarium"
        case .plant: "🌿 It will grow in your aquarium"
        case .decor: "🏠 It will sit on the sand"
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
            VStack(spacing: 14) {
                Text(thing.picture)
                    .font(.system(size: 96))
                    .frame(width: 160, height: 160)
                    .background(Circle().fill(Color(hex: 0xEAF6FF)))
                    .overlay(Circle().strokeBorder(Color(hex: 0xBFE3FF), lineWidth: 4))
                Text(thing.name.capitalisedFirst)
                    .font(Theme.font(34, .heavy))
                    .foregroundStyle(Theme.ink)
                Text(becomes)
                    .font(Theme.font(15, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.6))
                VStack(spacing: 6) {
                    Text("Did you know?")
                        .font(Theme.font(17, .heavy))
                        .foregroundStyle(Color(hex: 0xE0A800))
                    Text(thing.fact)
                        .font(Theme.font(21, .bold))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: 540)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.lemon.opacity(0.35)))
                Text(thing.question)
                    .font(Theme.font(20, .heavy))
                    .foregroundStyle(Theme.sky)
                    .multilineTextAlignment(.center)
                HStack(spacing: 18) {
                    GlossyCircleButton(symbol: "speaker.wave.2.fill", tint: Theme.sky, size: 56, label: "Read it again") {
                        narrator.say(spoken)
                    }
                    GlossyPillButton(title: made ? "Make another" : "Make my own", symbol: "paintbrush.pointed.fill",
                                     height: 66) {
                        narrator.stop()
                        onMake()
                    }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 30)
            .frame(width: 640)
            .background(RoundedRectangle(cornerRadius: 36, style: .continuous).fill(.white))
            .overlay(alignment: .topTrailing) {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 48, label: "Close", action: close)
                    .offset(x: 16, y: -16)
            }
            .shadow(color: .black.opacity(0.3), radius: 24, y: 12)
        }
        .onAppear { narrator.say(spoken) }
        .onDisappear { narrator.stop() }
    }

    private var spoken: String { "\(thing.name.capitalisedFirst). \(thing.fact) \(thing.question)" }

    private func close() {
        narrator.stop()
        onClose()
    }
}

extension String {
    /// "musk deer" → "Musk deer" (names that are already capitalised stay as they are).
    var capitalisedFirst: String { prefix(1).uppercased() + dropFirst() }
}

#Preview(traits: .landscapeLeft) {
    DiscoverBoard(theme: .uttarakhandDay, discovery: .uttarakhand, onMake: { _ in }, onAnything: {}, onClose: {})
        .environment(GameState(store: .inMemory()))
}

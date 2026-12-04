import SwiftUI

/// 🎉 Themes before it opens: what Themes is, and the one goal first. Build
/// your own aquarium (3 fish, 2 plants, 2 decorations), then Themes opens.
/// Each row ticks itself as the child makes things. Read aloud.
struct ThemesLockedCard: View {
    /// "Make something now": opens Aqua Art.
    var onMake: () -> Void
    var onClose: () -> Void

    @Environment(GameState.self) private var game
    @State private var shown = false
    @State private var narrator = ThemeNarrator()

    var body: some View {
        let c = game.homeTankCounts
        ZStack {
            Color.black.opacity(shown ? 0.35 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
            VStack(spacing: 18) {
                // A peek at what's inside: festival bubbles, behind a lock.
                ZStack {
                    HStack(spacing: -14) {
                        ForEach(["🪔", "🎄", "🇮🇳", "🏔️", "🪁"], id: \.self) { emoji in
                            Text(emoji)
                                .font(.system(size: 40))
                                .frame(width: 72, height: 72)
                                .background(Circle().fill(Color(hex: 0xEAF6FF)))
                                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                        }
                    }
                    .saturation(0.5)
                    .opacity(0.8)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(GlossyBlob(shape: Circle(), tint: Color(hex: 0xFFB36B)))
                }
                Text("Themes")
                    .font(Theme.font(40, .heavy))
                Text("Special aquariums for festivals and special days!")
                    .font(Theme.font(20, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.75))
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 10) {
                    Text("First, make your own aquarium:")
                        .font(Theme.font(20, .heavy))
                    goalRow("🐟", "Fish", have: c.fish, need: GameRules.themesNeedFish)
                    goalRow("🌿", "Plants", have: c.plants, need: GameRules.themesNeedPlants)
                    goalRow("🏠", "Decorations", have: c.decor, need: GameRules.themesNeedDecor)
                }
                .padding(18)
                .frame(maxWidth: 460, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.lemon.opacity(0.35)))

                HStack(spacing: 16) {
                    GlossyCircleButton(symbol: "speaker.wave.2.fill", tint: Theme.sky, size: 56, label: "Say it again") {
                        narrator.say(spokenGoal)
                    }
                    GlossyPillButton(title: "Make something", symbol: "paintbrush.pointed.fill", height: 64) {
                        narrator.stop()
                        onMake()
                    }
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 40)
            .padding(.vertical, 30)
            .frame(width: 620)
            .background(RoundedRectangle(cornerRadius: 36, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous).strokeBorder(Color(hex: 0xFFB36B), lineWidth: 8))
            .overlay(alignment: .topTrailing) {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 48, label: "Close", action: close)
                    .offset(x: 16, y: -16)
            }
            .shadow(color: .black.opacity(0.3), radius: 24, y: 12)
            .scaleEffect(shown ? 1 : 0.7)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { shown = true }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.4))
                narrator.say(spokenGoal)
            }
        }
        .onDisappear { narrator.stop() }
    }

    private var spokenGoal: String {
        "Themes are special aquariums for festivals and special days! But first, make your own aquarium: "
            + "\(GameRules.themesNeedFish) fish, \(GameRules.themesNeedPlants) plants and \(GameRules.themesNeedDecor) decorations. "
            + "Then Themes will open!"
    }

    private func goalRow(_ emoji: String, _ name: String, have: Int, need: Int) -> some View {
        let done = have >= need
        return HStack(spacing: 12) {
            Text(emoji).font(.system(size: 28))
            Text(name).font(Theme.font(20, .bold))
            Spacer()
            Text("\(min(have, need)) of \(need)")
                .font(Theme.font(18, .heavy))
                .foregroundStyle(done ? Theme.leafDark : Theme.ink.opacity(0.7))
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(done ? Theme.leaf : Theme.ink.opacity(0.3))
        }
        .accessibilityElement(children: .combine)
    }

    private func close() {
        narrator.stop()
        withAnimation(.easeIn(duration: 0.18)) { shown = false }
        Task {
            try? await Task.sleep(for: .seconds(0.18))
            onClose()
        }
    }
}

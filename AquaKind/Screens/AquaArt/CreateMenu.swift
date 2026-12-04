import SwiftUI

/// What Aqua Art makes. Each has its own job in the tank.
enum ArtCategory: String, CaseIterable, Identifiable {
    case fish, plant, decor
    var id: String { rawValue }

    var title: String {
        switch self {
        case .fish: "Fish"
        case .plant: "Plants"
        case .decor: "Decor"
        }
    }

    var icon: String {
        switch self {
        case .fish: "fish.fill"
        case .plant: "leaf.fill"
        case .decor: "house.fill"
        }
    }

    var colour: Color {
        switch self {
        case .fish: Theme.sunshine
        case .plant: Theme.mint
        case .decor: Theme.pink
        }
    }

    /// What it does in the tank.
    var role: String {
        switch self {
        case .fish: "Swims, has a name and a personality"
        case .plant: "Grows from the sand and sways"
        case .decor: "Sits on the sand. Fish hide and sleep in it"
        }
    }

    var drawTitle: String {
        switch self {
        case .fish: "Draw your own fish"
        case .plant: "Draw your own plant"
        case .decor: "Draw your own decoration"
        }
    }

}

/// "What shall we make?": a small card over the live tank (the fish keep
/// swimming behind it). One tap on a bubble and the child is drawing.
struct CreateMenu: View {
    var onPick: (ArtCategory) -> Void
    var onClose: () -> Void

    @Environment(GameState.self) private var game
    @State private var shown = false
    @State private var fullNote: String?

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.28 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
            VStack(spacing: 22) {
                HStack(alignment: .top, spacing: 30) {
                    ForEach(ArtCategory.allCases) { c in
                        VStack(spacing: 8) {
                            BubbleChoice(title: c.title, tint: Color(hex: 0x8FD3FF)) {
                                picture(c)
                            } action: {
                                pick(c)
                            }
                            .overlay(alignment: .topTrailing) {
                                if !hasRoom(c) {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 18, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .frame(width: 38, height: 38)
                                        .background(GlossyBlob(shape: Circle(), tint: Color(hex: 0x8A97A8)))
                                }
                            }
                            // In a theme aquarium: an idea for each (just an idea, never a rule).
                            // Themes with creative guidance show none here: the idea comes from
                            // 💡 on the paper, different for every child (docs/Theme_Christmas.md §7).
                            if game.activeTheme?.creative == nil, let idea = game.activeTheme?.prompts[c] {
                                Text(idea)
                                    .font(Theme.font(15, .bold))
                                    .foregroundStyle(Theme.ink.opacity(0.65))
                                    .multilineTextAlignment(.center)
                                    .frame(width: 150)
                            }
                        }
                    }
                }
                if let fullNote {
                    Text(fullNote)
                        .font(Theme.font(16, .heavy))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 44)
            // Room for the ribbon, which now hangs over the top edge (see below).
            .padding(.top, 60)
            .padding(.bottom, 30)
            .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(Color(hex: 0xFBFAF6)))
            .overlay(RoundedRectangle(cornerRadius: 40, style: .continuous).strokeBorder(Color(hex: 0x8FD3FF), lineWidth: 8))
            // The ribbon is drawn after the blue border, so it sits on top of
            // it. (Inside the card, the border was painted over the ribbon.)
            .overlay(alignment: .top) {
                RibbonTitle(text: game.activeTheme.map { "\($0.emoji) What shall we make?" } ?? "What shall we make?")
                    .offset(y: -30)
            }
            .overlay(alignment: .topTrailing) {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 48, label: "Close", action: close)
                    .offset(x: 16, y: -16)
            }
            .shadow(color: .black.opacity(0.25), radius: 20, y: 10)
            .scaleEffect(shown ? 1 : 0.6)
            .opacity(shown ? 1 : 0)
        }
        .animation(.spring(duration: 0.3), value: fullNote)
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { shown = true }
        }
    }

    @ViewBuilder
    private func picture(_ c: ArtCategory) -> some View {
        switch c {
        case .fish:
            BubblesFishView(paint: .classic, outlineDone: true, scale: 0.34)
        case .plant:
            PlantView(kind: .lotus, paint: PlantPaint(colors: [.leaves: 0x5CC46B, .tips: 0xFF8FB8]), scale: 0.17)
        case .decor:
            DecorOutlineView(outline: .castle, paint: ["walls": 0xC3CCD6, "roofs": 0x8E7CF0, "door": 0xA0673A, "flag": 0xE84545],
                             scale: 0.27)
        }
    }

    private func hasRoom(_ c: ArtCategory) -> Bool {
        c == .fish ? game.canAddFish : game.hasRoom
    }

    private func pick(_ c: ArtCategory) {
        guard hasRoom(c) else {
            fullNote = game.data.tankLook.nextSizeCost != nil
                ? "Your aquarium is full! Make it bigger with stars in your Profile, or put something in its pot."
                : "Your aquarium is full! Put something in its pot to make room."
            return
        }
        onPick(c)
    }

    private func close() {
        withAnimation(.easeIn(duration: 0.18)) { shown = false }
        Task {
            try? await Task.sleep(for: .seconds(0.18))
            onClose()
        }
    }
}

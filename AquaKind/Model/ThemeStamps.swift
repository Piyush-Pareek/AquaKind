import SwiftUI

/// ⭐ Theme stamps (docs/Theme_Christmas.md §11): a theme's stamp for one
/// year goes to a child who played its story *and* made at least one thing in
/// that year's aquarium. Worked out from what's already saved, so there is
/// nothing extra to store or to get out of step.
extension GameState {
    func hasStamp(_ theme: ThemeDay, year: Int) -> Bool {
        guard data.themeStoriesPlayed.contains(theme.id) else { return false }
        return allTanks.contains { $0.themeID == theme.id && $0.year == year && !$0.isEmpty }
    }

    /// The stamp of the aquarium on Home ("christmas-2026"), once it's earned.
    var activeStamp: String? {
        let tank = currentTank
        guard let theme = tank.theme, let year = tank.year, hasStamp(theme, year: year) else { return nil }
        return tankID(theme, year: year)
    }

    /// Whether this tank's stamp has been earned (My Aquariums).
    func stampEarned(_ tank: TankSave) -> Bool {
        guard let theme = tank.theme, let year = tank.year else { return false }
        return hasStamp(theme, year: year)
    }
}

/// Each stamp thumps onto the screen only once.
enum StampShown {
    static func seen(_ id: String) -> Bool { UserDefaults.standard.bool(forKey: "stamp.shown.\(id)") }
    static func mark(_ id: String) { UserDefaults.standard.set(true, forKey: "stamp.shown.\(id)") }
}

/// The stamp itself: a round, slightly tilted rubber stamp with the theme's
/// picture, its name and the year, in the theme's ink.
struct ThemeStampBadge: View {
    let theme: ThemeDay
    let year: Int
    var size: CGFloat = 220

    var body: some View {
        let ink = Color(hex: theme.ink)
        ZStack {
            Circle().fill(Color(hex: theme.paper))
            Circle().strokeBorder(ink, lineWidth: size * 0.035).padding(size * 0.03)
            Circle().strokeBorder(ink.opacity(0.5), style: StrokeStyle(lineWidth: size * 0.012, dash: [size * 0.03, size * 0.02]))
                .padding(size * 0.1)
            VStack(spacing: size * 0.01) {
                Text(theme.emoji).font(.system(size: size * 0.34))
                Text(theme.name.uppercased())
                    .font(.system(size: size * 0.1, weight: .black, design: .serif))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(String(year))
                    .font(.system(size: size * 0.09, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink.opacity(0.75))
            }
            .padding(.horizontal, size * 0.16)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(-8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(theme.name) \(year) stamp")
    }
}

/// "You earned the Christmas stamp!": the stamp thumps down onto the tank,
/// with a sparkle, then lifts away by itself (about 3 s). Shown once per stamp.
struct ThemeStampMoment: View {
    let theme: ThemeDay
    let year: Int
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false
    @State private var narrator = ThemeNarrator()

    var body: some View {
        ZStack {
            Color.black.opacity(down ? 0.3 : 0).ignoresSafeArea()
            VStack(spacing: 22) {
                ThemeStampBadge(theme: theme, year: year, size: 260)
                    .scaleEffect(down ? 1 : 2.4)
                    .opacity(down ? 1 : 0)
                Text("You earned the \(theme.name) stamp!")
                    .font(Theme.font(34, .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                    .opacity(down ? 1 : 0)
            }
        }
        .allowsHitTesting(false)
        .task {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 0.55)) {
                down = true
            }
            try? await Task.sleep(for: .seconds(0.25))
            SoundPlayer.shared.play(.yay, volume: 0.6)
            narrator.say("You earned the \(theme.name) stamp!")
            try? await Task.sleep(for: .seconds(2.8))
            withAnimation(.easeIn(duration: 0.3)) { down = false }
            try? await Task.sleep(for: .seconds(0.3))
            onDone()
        }
        .onDisappear { narrator.stop() }
    }
}

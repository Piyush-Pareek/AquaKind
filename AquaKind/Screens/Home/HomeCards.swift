import SwiftUI

// Cards that pop up over the home tank, and the decorations on the sand.

/// "Good morning!": what the fish need today. Prototype: 2-Daily-20-welcome.
struct WelcomeCard: View {
    var onGo: () -> Void
    var onLater: () -> Void

    @Environment(GameState.self) private var game

    var body: some View {
        let fishName = game.bubbles?.name ?? "Bubbles"
        let left = game.missionsLeft()
        VStack(alignment: .leading, spacing: 14) {
            Text("\(greeting), \(game.childName)!").font(Theme.font(32))
            Text(needsText(fishName: fishName)).font(Theme.font(18, .bold))
            VStack(alignment: .leading, spacing: 8) {
                ForEach(left.prefix(3)) { mission in
                    HStack(spacing: 10) {
                        Image(systemName: mission.systemImage)
                            .font(.system(size: 20, weight: .bold))
                            .frame(width: 30)
                        Text(mission.title).font(Theme.font(19))
                        Spacer()
                        Text(game.currentMeal()?.mission == mission ? "now" : "+\(mission.reward)")
                            .font(Theme.font(16, .bold))
                    }
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.lemon.opacity(0.5)))
            HStack {
                Button("Later", action: onLater).buttonStyle(.chunkySecondary)
                Spacer()
                Button("Let's go!", action: onGo).buttonStyle(.chunky)
            }
        }
        .padding(26)
        .frame(width: 480)
        .chunkyCard(cornerRadius: 30, shadow: 8)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        return hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
    }

    private func needsText(fishName: String) -> String {
        var needs: [String] = []
        if game.foodLevel() < 0.6 { needs.append("\(fishName) is hungry") }
        if game.cleanLevel() < 0.6 { needs.append("the glass is a bit smudgy") }
        if needs.isEmpty { return "Here's what to do today for a Good Day." }
        let text = needs.joined(separator: " and ")
        return text.prefix(1).uppercased() + String(text.dropFirst()) + "."
    }
}

/// The Good Day card. Prototypes: 2-Daily-25-goodday, 2-Daily-26-reunion.
struct CelebrationCard: View {
    let celebration: Celebration
    var onDone: () -> Void

    @Environment(GameState.self) private var game

    var body: some View {
        VStack(spacing: 16) {
            switch celebration.kind {
            case .goodDay(let streak, let goodDays, let star):
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(Theme.sunshine)
                    .symbolEffect(.bounce, value: celebration.id)
                Text("Good Day!").font(Theme.font(40))
                row("Bonus", "+\(GameRules.goodDayBonus) stars")
                row("Streak", "\(max(0, streak - 1)) → \(streak) days")
                row("Good Days", "\(goodDays - 1) → \(goodDays)")
                if star { row("Weekly Star", "A whole week! ⭐") }
                Button("Yay!", action: onDone).buttonStyle(.chunky)
            }
        }
        .padding(30)
        .frame(width: 500)
        .chunkyCard(cornerRadius: 32, shadow: 8)
        .sensoryFeedback(.success, trigger: celebration.id)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Theme.font(19, .bold))
            Spacer()
            Text(value).font(Theme.font(21))
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.lemon.opacity(0.5)))
    }
}

/// Ready-made decorations, sitting on the sand.
struct DecorLayer: View {
    let decor: [Decor]
    let size: CGSize
    /// In a plain window: where the sand starts (share of the height). Each
    /// decoration then stands right on it (a bit bigger, so it reads clearly).
    var sandTop: CGFloat? = nil
    /// The thing being carried by the child's finger (it lifts and follows).
    var moving: TankItemID? = nil
    var moveOffset: CGSize = .zero
    var moveScale: CGFloat = 1

    /// Where a decoration really is (its middle, design space) and its size.
    static func placement(of item: Decor) -> (x: CGFloat, y: CGFloat, size: CGFloat) {
        let spot = item.kind.spot
        guard let place = item.place else { return (spot.x, spot.y, spot.size) }
        return (CGFloat(place.x), CGFloat(place.y), spot.size * CGFloat(place.scale))
    }

    var body: some View {
        ZStack {
            ForEach(decor.filter(\.inTank)) { item in
                let spot = Self.placement(of: item)
                let font = spot.size * size.designScale * (sandTop == nil ? 1 : 1.35)
                let lifted = moving == .decor(item.id)
                Text(item.kind.emoji)
                    .font(.system(size: font))
                    .scaleEffect(lifted ? moveScale : 1)
                    .shadow(color: .black.opacity(lifted ? 0.35 : 0.2), radius: lifted ? 12 : 3, y: lifted ? 14 : 4)
                    .position(sandTop.map { top in
                        // Back row a little higher, front row lower: all on the sand.
                        let row = (spot.y - 690) / 834 * size.height * 0.6
                        return CGPoint(x: size.fromDesign(spot.x, 0).x, y: size.height * top + row - font * 0.36)
                    } ?? size.fromDesign(spot.x, spot.y))
                    .offset(lifted ? moveOffset : .zero)
                    .accessibilityLabel(item.kind.title)
            }
        }
        .allowsHitTesting(false)
    }
}

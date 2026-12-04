import SwiftUI

// Removed 2026-12-04 with Ocean Walk. The fish castle part stayed in
// AquaKind/Screens/Home/FishCastle.swift (the tank's castle still opens it).

// MARK: - The Coral Colony

/// A little town deep in the ocean: the grand castle, the Fish Post, and
/// shops. Each place opens with a chapter.
struct CoralColonyView: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var place: Place?

    enum Place: String, Identifiable, CaseIterable {
        case castle, post, deco, snack, stickers, music
        var id: String { rawValue }

        var title: String {
            switch self {
            case .castle: "Grand Fish Castle"
            case .post: "Fish Post"
            case .deco: "Deco Shop"
            case .snack: "Snack Shack"
            case .stickers: "Sticker Stall"
            case .music: "Music Hall"
            }
        }

        var emoji: String {
            switch self {
            case .castle: "🏰"
            case .post: "📮"
            case .deco: "🛍️"
            case .snack: "🍤"
            case .stickers: "🎟️"
            case .music: "🎧"
            }
        }

        var feature: GameRules.Feature {
            switch self {
            case .castle: .colony
            case .post: .fishPost
            case .deco: .decoShop
            case .snack: .snackShack
            case .stickers: .stickerStall
            case .music: .musicHall
            }
        }

        var colour: UInt32 {
            switch self {
            case .castle: 0xE8DCC4
            case .post: 0xFF8A80
            case .deco: 0xB39DDB
            case .snack: 0xFFCC80
            case .stickers: 0x80DEEA
            case .music: 0xF48FB1
            }
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                DeepSea(t: t)
                VStack(spacing: 16) {
                    HStack {
                        Button { dismiss() } label: { Label("Swim home", systemImage: "house.fill") }.buttonStyle(.chunkySecondary)
                        Spacer()
                        Text("🪸 The Coral Colony").font(Theme.font(36)).foregroundStyle(.white)
                            .shadow(color: Color(hex: 0x4FD8FF), radius: 10)
                        Spacer()
                        Text("Moti \(game.data.moti)").font(Theme.font(20)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 16).frame(height: 46)
                            .background(Capsule().fill(Theme.cream))
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 24)
                    if !game.isOpen(.colony) {
                        Spacer()
                        Text("The Coral Colony is deep, deep down.\nIt opens in Chapter \(GameRules.Feature.colony.chapter). Keep having Good Days!")
                            .font(Theme.font(28)).foregroundStyle(.white).multilineTextAlignment(.center)
                        Spacer()
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(alignment: .bottom, spacing: 26) {
                                ForEach(Place.allCases) { p in building(p, t: t) }
                            }
                            .padding(.horizontal, 40)
                            .padding(.top, 40)
                        }
                        Text("Tap a building to go inside").font(Theme.font(18, .bold)).foregroundStyle(.white.opacity(0.9))
                            .padding(.bottom, 20)
                    }
                }
            }
        }
        .statusBarHidden()
        .fullScreenCover(item: $place) { p in
            switch p {
            case .castle: FishCastleView(grand: true)
            case .post: FishPostView()
            case .deco: ShopCover()
            case .snack: StallView(kind: .snack)
            case .stickers: StallView(kind: .stickers)
            case .music: DJParty()
            }
        }
    }

    private func building(_ p: Place, t: Double) -> some View {
        let open = game.isOpen(p.feature)
        let tall: CGFloat = p == .castle ? 420 : 300
        return Button {
            guard open else { return }
            SoundPlayer.shared.play(.whoosh, volume: 0.5)
            place = p
        } label: {
            VStack(spacing: 0) {
                Text(p.emoji).font(.system(size: p == .castle ? 120 : 90))
                    .offset(y: CGFloat(sin(t * 1.5 + Double(p.title.count))) * 4)
                ZStack {
                    RoundedRectangle(cornerRadius: 26).fill(Color(hex: p.colour))
                    VStack(spacing: 10) {
                        HStack(spacing: 14) {
                            ForEach(0..<2, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0xFFE9A8).opacity(open ? 0.9 : 0.3))
                                    .frame(width: 46, height: 46)
                                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.ink, lineWidth: 3))
                            }
                        }
                        Capsule().fill(Theme.ink.opacity(0.85)).frame(width: 60, height: 80)
                    }
                    if !open {
                        RoundedRectangle(cornerRadius: 26).fill(.black.opacity(0.5))
                        VStack(spacing: 6) {
                            Image(systemName: "lock.fill").font(.system(size: 34, weight: .bold))
                            Text("Chapter \(p.feature.chapter)").font(Theme.font(18))
                        }
                        .foregroundStyle(.white)
                    }
                }
                .frame(width: 220, height: tall - 120)
                .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Theme.ink, lineWidth: 4))
                Text(p.title).font(Theme.font(20)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.sunshine))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                    .offset(y: -20)
            }
        }
        .buttonStyle(.plain)
    }
}

/// The deep ocean: dark blue, light from far above, glowing specks and kelp.
private struct DeepSea: View {
    var t: Double

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0x14507A), Color(hex: 0x0A2A4A), Color(hex: 0x061528)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            for i in 0..<6 {
                let x = CGFloat(i) * size.width / 5 + CGFloat(sin(t * 0.3 + Double(i))) * 40
                var ray = Path()
                ray.move(to: CGPoint(x: x, y: 0)); ray.addLine(to: CGPoint(x: x + 80, y: 0))
                ray.addLine(to: CGPoint(x: x + 240, y: size.height)); ray.addLine(to: CGPoint(x: x + 60, y: size.height))
                ctx.fill(ray, with: .color(.white.opacity(0.05)))
            }
            for i in 0..<60 {
                let x = CGFloat((i * 173) % Int(max(1, size.width)))
                let y = (CGFloat((i * 89) % Int(max(1, size.height))) - CGFloat(t * 12)).truncatingRemainder(dividingBy: size.height)
                let yy = y < 0 ? y + size.height : y
                let glow = 0.4 + 0.6 * abs(sin(t + Double(i)))
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: yy, width: 4, height: 4)), with: .color(Color(hex: 0x9FF3FF).opacity(glow)))
            }
            for i in 0..<14 {
                let base = CGPoint(x: CGFloat(i) * size.width / 13, y: size.height)
                var kelp = Path()
                kelp.move(to: base)
                for k in 1...6 {
                    let f = CGFloat(k) / 6
                    kelp.addLine(to: CGPoint(x: base.x + CGFloat(sin(t + Double(i) + Double(f) * 3)) * 18 * f, y: base.y - 200 * f))
                }
                ctx.stroke(kelp, with: .color(Color(hex: 0x1F6B4A)), style: StrokeStyle(lineWidth: 14, lineCap: .round))
            }
            ctx.fill(Path(CGRect(x: 0, y: size.height - 60, width: size.width, height: 60)), with: .color(Color(hex: 0x3A3326)))
        }
        .ignoresSafeArea()
    }
}

/// The Deco Shop in the Colony (the same decorations as the tank shop).
private struct ShopCover: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { ShopView { _ in dismiss() } }
}

// MARK: - Fish Post: letters from your fish about your week

struct FishPostView: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var reply: String?

    var body: some View {
        DailyScaffold(title: "Fish Post 📮", subtitle: "Letters from your fish about your week") {
            ScrollView {
                VStack(spacing: 20) {
                    ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                if let f = letter.fish { FishPortrait(fish: f, width: 90) }
                                Text("From \(letter.from)").font(Theme.font(22))
                                Spacer()
                                Text("💌").font(.system(size: 40))
                            }
                            Text(letter.text).font(Theme.font(20, .bold)).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(22)
                        .frame(maxWidth: 820, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0xFFFBEF)))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.ink, lineWidth: 3))
                    }
                    Text("Send a reply").font(Theme.font(22))
                    HStack(spacing: 12) {
                        ForEach(["💛 Thank you!", "💪 I'll do it again!", "🎉 That was fun!", "🙏 It was a bit hard"], id: \.self) { r in
                            Button(r) {
                                reply = r
                                SoundPlayer.shared.play(.sparkle, volume: 0.5)
                            }
                            .buttonStyle(.chunkySecondary)
                        }
                    }
                    if let reply {
                        Text(replyAnswer(reply)).font(Theme.font(20, .bold)).multilineTextAlignment(.center)
                            .padding(16).background(RoundedRectangle(cornerRadius: 16).fill(Theme.lemon))
                    }
                }
                .padding(.vertical, 10)
            }
        }
    }

    private struct Letter { var from: String; var fish: Fish?; var text: String }

    private var letters: [Letter] {
        let name = game.childName
        let week = game.lastWeek()
        let jobDays = week.filter { $0.tasksConfirmed > 0 }.count
        let goodDays = week.filter(\.goodDay).count
        let bubbles = game.bubbles
        let fishName = bubbles?.name ?? "Bubbles"
        var list: [Letter] = []
        let job = game.data.homeTasks.first
        var main = "Dear \(name),\n\n"
        let finds = Set(game.data.oceanFinds).count
        if !game.data.parentMode {
            if goodDays == 0 {
                main += "I missed you this week! Come and feed me tomorrow, and let's play tap-the-glass. I saved a bubble for you."
            } else {
                main += "This week we had \(goodDays) Good Day\(goodDays == 1 ? "" : "s") together! Thank you for the yummy food and the clean water. "
                if finds > 0 { main += "We've found \(finds) treasure\(finds == 1 ? "" : "s") on our ocean walks. " }
                main += "You're the best fish-keeper ever."
            }
        } else if game.data.homeTasks.isEmpty {
            main += "This week we had \(goodDays) Good Day\(goodDays == 1 ? "" : "s") together. Ask a grown-up to give you a home job, and I'll do a tank job at the same time!"
        } else if jobDays == 0 {
            main += "I missed doing our jobs together this week! Tomorrow, shall we \(job.map { $0.title.lowercased() } ?? "do a home job") together? I'll tidy my tank while you do it."
        } else {
            main += "This week you helped at home on \(jobDays) day\(jobDays == 1 ? "" : "s")! "
            if let job { main += "Every time you did \(job.title.lowercased()), I did my tank job too. " }
            main += "We had \(goodDays) Good Day\(goodDays == 1 ? "" : "s"). I'm so proud of you."
        }
        main += "\n\nLove,\n\(fishName) 🫧"
        list.append(Letter(from: fishName, fish: bubbles, text: main))
        // The story's letters: Mumma's from the river, then Grandma Turtle's.
        if game.chapter >= 3 && !game.hasMumma {
            list.insert(Letter(from: "Mumma 💌", fish: nil, text: """
                My dear Bubbles,

                I'm safe! After the storm the river is all muddy, so I can't swim to you yet. \
                When your water stays clean, the pipes will be clean too, and I'll follow them all the way to you.

                \(name), thank you for looking after my little one. Please keep the water fresh for me.

                Love,
                Mumma 🐟
                """), at: 0)
        }
        if game.isQuestDone(.pearls) {
            let map = game.chapter >= 6
                ? "I've given you my old map. Follow it on your next ocean walk and look for the old coin!"
                : "If I ever find something special in the ocean, it will be for you."
            list.append(Letter(from: "Grandma Turtle 🐢", fish: nil, text: """
                Dear \(name),

                Thank you for finding my 3 pearls. You have a kind heart. \(map)

                Slowly but surely,
                Grandma Turtle
                """))
        }
        for f in game.data.fish where f.id != bubbles?.id {
            if f.id == GameRules.mummaID {
                list.append(Letter(from: "Mumma", fish: f, text: "Dear \(name), every night I sing Bubbles the river lullaby, and every morning I'm thankful for you. You gave my family a home. 💛"))
                continue
            }
            let text: String
            switch f.traits {
            case .playful: text = game.data.parentMode
                ? "Hi \(name)! When you finish your jobs, we have more time to play. Race you tomorrow! 🏁"
                : "Hi \(name)! Race you around the castle tomorrow! 🏁"
            case .curious: text = game.data.parentMode
                ? "\(name), how do you make a bed so neat? Teach me! I tried with my shell bed. 🐚"
                : "\(name), what is it like outside the water? Tell me everything! 🐚"
            case .bossy: text = "Captain \(name)! Good work this week. Next week: even better! ⭐️"
            case .sleepy: text = "Yawn… thanks for feeding us on time, \(name). I sleep so well. 😴"
            case .shy: text = "I'm a bit shy, but… thank you for looking after us. 💛"
            }
            list.append(Letter(from: f.name, fish: f, text: text))
        }
        return list
    }

    private func replyAnswer(_ r: String) -> String {
        let fishName = game.bubbles?.name ?? "Bubbles"
        if r.contains("hard") { return "\(fishName) says: Hard jobs get easier every time. I'll be right there with you!" }
        if r.contains("again") { return "\(fishName) says: Yay! Same time tomorrow? I'll be ready!" }
        if r.contains("fun") { return "\(fishName) says: Fun jobs are the best jobs! 🎉" }
        return "\(fishName) says: You're welcome! Friends help each other. 💛"
    }
}

// MARK: - Snack Shack and Sticker Stall

struct StallView: View {
    enum Kind { case snack, stickers }
    let kind: Kind
    @Environment(GameState.self) private var game
    @State private var note: String?

    private var items: [(emoji: String, title: String, price: Int)] {
        switch kind {
        case .snack: [("🍪", "Seaweed cookie", 10), ("🍤", "Shrimp roll", 15), ("🧋", "Bubble tea", 20), ("🍉", "Sea melon", 12)]
        case .stickers: [("🐬", "Dolphin", 15), ("🐙", "Octopus", 15), ("🦀", "Crab", 15), ("🌈", "Rainbow", 20), ("👑", "Crown", 30), ("🏆", "Trophy", 30)]
        }
    }

    var body: some View {
        DailyScaffold(title: kind == .snack ? "Snack Shack 🍤" : "Sticker Stall 🎟️",
                      subtitle: kind == .snack ? "Snack stickers for your notebook. (Real fish only need a pinch of food!)"
                                               : "Stickers for your notebook, paid with Moti") {
            VStack(spacing: 20) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 18)], spacing: 18) {
                    ForEach(items, id: \.emoji) { item in
                        VStack(spacing: 8) {
                            Text(item.emoji).font(.system(size: 70))
                            Text(item.title).font(Theme.font(20))
                            Button("Buy · \(item.price) Moti") {
                                if game.spendMoti(item.price) {
                                    game.addOceanFind(item.emoji)
                                    SoundPlayer.shared.play(.yay, volume: 0.6)
                                    note = "\(item.emoji) is in your sticker sheet! Cut it out in your notebook."
                                } else {
                                    note = "Not enough Moti yet. Feeding, cleaning and Good Days earn more!"
                                }
                            }
                            .buttonStyle(.chunky)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .chunkyCard(cornerRadius: 24, shadow: 5)
                    }
                }
                if let note { Text(note).font(Theme.font(20, .bold)).padding(14).background(Capsule().fill(Theme.lemon)) }
            }
        }
    }
}

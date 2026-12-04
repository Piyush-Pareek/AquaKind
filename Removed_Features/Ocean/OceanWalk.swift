import SwiftUI

/// The ocean walk: put on your diving suit and take one or two of your fish
/// for a swim in the big ocean, like walking a pet. Your fish follow you,
/// chat with each other and with you, meet sea creatures, find treasures
/// (they become stickers for the notebook), help Grandma Turtle find her
/// pearls, send a postcard to the Scrapbook, and gently remind you about
/// meals and home jobs. After a few minutes they get sleepy and want to go home.
struct OceanWalk: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var picked: [Fish.ID] = []
    @State private var walking = false
    @State private var showColony = false

    private var companions: [Fish] { picked.compactMap { id in game.data.fish.first { $0.id == id } } }

    var body: some View {
        Group {
            if walking && !companions.isEmpty {
                OceanScene(companions: companions) { dismiss() }
            } else {
                picker
            }
        }
        .statusBarHidden()
        .fullScreenCover(isPresented: $showColony) { CoralColonyView() }
    }

    private var isNight: Bool { game.isNight() }

    private var picker: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x7FD6F0), Color(hex: 0x1E6F9F)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            // The fish list scrolls (lots of fish made it taller than the
            // screen, and pushed Back off the top).
            ScrollView {
            VStack(spacing: 22) {
                Text("Ocean walk 🌊").font(Theme.font(44)).foregroundStyle(.white).shadow(color: Theme.ink, radius: 0, x: 3, y: 3)
                Button { showColony = true } label: {
                    Label(game.isOpen(.colony) ? "Swim down to the Coral Colony 🪸" : "Coral Colony · Chapter \(GameRules.Feature.colony.chapter) 🔒",
                          systemImage: "building.columns.fill")
                }
                .buttonStyle(.chunkySecondary)
                .disabled(!game.isOpen(.colony))
                if isNight {
                    Text("The ocean is dark and your fish are sleepy.\nLet's go for a walk tomorrow! 🌙")
                        .font(Theme.font(26)).multilineTextAlignment(.center).foregroundStyle(.white)
                } else {
                    Text("Pick one or two fish to take for a swim").font(Theme.font(24, .bold)).foregroundStyle(.white)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 18)], spacing: 18) {
                        ForEach(game.data.fish) { fish in
                            let on = picked.contains(fish.id)
                            Button {
                                if on { picked.removeAll { $0 == fish.id } } else if picked.count < 2 { picked.append(fish.id) }
                                SoundPlayer.shared.play(.bubble, volume: 0.5)
                            } label: {
                                VStack(spacing: 8) {
                                    FishPortrait(fish: fish, width: 150).frame(height: 120)
                                    Text(fish.name).font(Theme.font(20))
                                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 26, weight: .bold))
                                        .foregroundStyle(on ? Theme.leafDark : Theme.ink.opacity(0.4))
                                }
                                .foregroundStyle(Theme.ink)
                                .padding(14)
                                .frame(maxWidth: .infinity)
                                .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(on ? Theme.lemon : Theme.cream))
                                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Theme.ink, lineWidth: on ? 5 : 3))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: 900)
                    Button {
                        SoundPlayer.shared.play(.whoosh)
                        withAnimation { walking = true }
                    } label: { Label("Put on my diving suit!", systemImage: "figure.open.water.swim") }
                        .buttonStyle(.chunky)
                        .disabled(picked.isEmpty)
                        .opacity(picked.isEmpty ? 0.5 : 1)
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 100)
            .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        // Back, always in the corner.
        .overlay(alignment: .topLeading) {
            Button { dismiss() } label: { Label("Back", systemImage: "chevron.left") }
                .buttonStyle(.chunkySecondary)
                .padding(.leading, 40)
                .padding(.top, 30)
        }
    }
}

// MARK: - The swim

private struct OceanScene: View {
    let companions: [Fish]
    var onHome: () -> Void
    @Environment(GameState.self) private var game
    @State private var model = OceanModel()
    @State private var savedPostcard = Date.distantPast
    @State private var showColony = false

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let now = timeline.date
                let t = now.timeIntervalSinceReferenceDate
                let cam = model.camera
                ZStack {
                    OceanBackdrop(camera: cam, t: t)
                    // Sea creatures
                    ForEach(OceanModel.creatures.indices, id: \.self) { i in
                        let c = OceanModel.creatures[i]
                        let p = model.creaturePoint(i, t: t)
                        Text(c.emoji)
                            .font(.system(size: c.size))
                            .scaleEffect(x: c.facesLeft ? 1 : -1)
                            .position(x: p.x - cam, y: p.y)
                    }
                    // Treasures to find
                    ForEach(OceanModel.treasures.indices, id: \.self) { i in
                        if !model.found.contains(i) {
                            let tr = OceanModel.treasures[i]
                            ZStack {
                                Circle().fill(RadialGradient(colors: [.white.opacity(0.7), .clear], center: .center, startRadius: 0, endRadius: 46))
                                    .frame(width: 92, height: 92)
                                    .scaleEffect(1 + 0.12 * sin(t * 3 + Double(i)))
                                Text(tr.emoji).font(.system(size: 44))
                            }
                            .position(x: tr.x - cam, y: tr.y)
                        }
                    }
                    // Your fish, following you like a pet on a walk
                    ForEach(companions.indices, id: \.self) { i in
                        if i < model.buddies.count {
                            FishPortrait(fish: companions[i], width: 150)
                                .scaleEffect(x: model.buddyLeft[i] ? -1 : 1)
                                .rotationEffect(.degrees(sin(t * 3 + Double(i)) * 5))
                                .position(x: model.buddies[i].x - cam, y: model.buddies[i].y)
                        }
                    }
                    DiverView(initial: String(game.childName.prefix(1)), t: t)
                        .scaleEffect(x: model.facingLeft ? -1 : 1)
                        .position(x: model.diver.x - cam, y: model.diver.y + CGFloat(sin(t * 2)) * 6)
                    // Sparkles where treasure was found
                    ForEach(model.sparkles) { s in
                        let age = now.timeIntervalSince(s.at)
                        if age < 1.2 {
                            Text("✨").font(.system(size: 60 + age * 40)).opacity(1 - age / 1.2)
                                .position(x: s.point.x - cam, y: s.point.y - age * 60)
                        }
                    }
                    // Speech
                    ForEach(model.talk) { talk in
                        if talk.until > now {
                            SpeechBubble(text: talk.text, fontSize: 18)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: 380)
                                .position(x: min(geo.size.width - 200, max(200, model.anchor(for: talk.who, t: t).x - cam)),
                                          y: max(70, model.anchor(for: talk.who, t: t).y - 110))
                        }
                    }
                    hud(size: geo.size, now: now)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in model.target = CGPoint(x: v.location.x + model.camera, y: v.location.y) }
                        .onEnded { v in
                            if hypot(v.translation.width, v.translation.height) < 10 { model.tap(CGPoint(x: v.location.x + model.camera, y: v.location.y)) }
                        }
                )
                .onChange(of: now) { _, n in model.step(n) }
            }
            .onAppear { model.setup(game: game, companions: companions, size: geo.size) }
        }
        .ignoresSafeArea()
        .fullScreenCover(isPresented: $showColony) { CoralColonyView() }
    }

    private func hud(size: CGSize, now: Date) -> some View {
        ZStack {
            HStack(spacing: 14) {
                Button { onHome() } label: { Label("Swim home", systemImage: "house.fill") }
                    .buttonStyle(.chunkySecondary)
                Text("Ocean walk with \(companions.map(\.name).joined(separator: " & "))")
                    .font(Theme.font(22)).foregroundStyle(.white).shadow(color: Theme.ink, radius: 0, x: 2, y: 2)
                Spacer()
                Text("Found: \(model.found.count) / \(OceanModel.treasures.count)")
                    .font(Theme.font(20)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16).frame(height: 46)
                    .background(Capsule().fill(Theme.cream)).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                Button { postcard() } label: { Label("Postcard", systemImage: "camera.fill") }
                    .buttonStyle(.chunky)
                if game.isOpen(.colony) {
                    Button { showColony = true } label: { Label("Colony", systemImage: "building.columns.fill") }
                        .buttonStyle(.chunkySecondary)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 30)
            .padding(.horizontal, 40)

            Text("Tap or drag to swim · Tap a sea creature to say hi")
                .font(Theme.font(16, .bold)).foregroundStyle(.white.opacity(0.9))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 24)

            if model.tired {
                Button { onHome() } label: { Label("Swim home with my sleepy fish 🏠", systemImage: "moon.zzz.fill") }
                    .buttonStyle(.chunky)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 70)
            }
            if now.timeIntervalSince(savedPostcard) < 2.5 {
                Text("Postcard saved in your Scrapbook! 📮")
                    .font(Theme.font(22)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 22).frame(height: 56)
                    .background(Capsule().fill(Theme.sunshine)).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 100)
            }
        }
    }

    private func postcard() {
        let finds = model.found.sorted().map { OceanModel.treasures[$0].emoji }
        let card = OceanPostcard(companions: companions, finds: finds, name: game.childName, date: .now)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 2
        guard let image = renderer.uiImage, let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        game.addPhoto(jpeg, title: "Ocean walk with \(companions.map(\.name).joined(separator: " & "))")
        SoundPlayer.shared.play(.camera)
        savedPostcard = .now
    }
}

/// Everything that moves on the walk, stepped every frame.
@Observable
final class OceanModel {
    struct Creature {
        var emoji: String
        var name: String
        var x: CGFloat
        var y: CGFloat
        var size: CGFloat
        var line: String
        var facesLeft = true
        var drift: CGFloat = 40
    }
    struct Treasure {
        var emoji: String
        var name: String
        var x: CGFloat
        var y: CGFloat
    }
    struct Talk: Identifiable {
        let id = UUID()
        var who: Who
        var text: String
        var until: Date
    }
    enum Who: Equatable { case buddy(Int), creature(Int), diver }
    struct Sparkle: Identifiable {
        let id = UUID()
        var point: CGPoint
        var at: Date
    }

    static let worldWidth: CGFloat = 6400

    static let creatures: [Creature] = [
        Creature(emoji: "🐢", name: "Grandma Turtle", x: 900, y: 420, size: 110,
                 line: "Oh dear, I've lost my 3 pearls somewhere in the ocean. Can you find them?"),
        Creature(emoji: "🦀", name: "Crab", x: 1500, y: 700, size: 70, line: "Pinch pinch! I tidy my sand castle every morning!", facesLeft: false, drift: 20),
        Creature(emoji: "🐬", name: "Dolphin", x: 2100, y: 300, size: 120, line: "Wanna race? Ha! Too slow!", drift: 160),
        Creature(emoji: "🐙", name: "Octopus", x: 2700, y: 620, size: 100, line: "Eight arms means I can help with eight jobs at once!"),
        Creature(emoji: "🐡", name: "Puffer", x: 3200, y: 380, size: 80, line: "Don't make me puff up! Hee hee.", facesLeft: false),
        Creature(emoji: "🦭", name: "Seal", x: 3700, y: 520, size: 110, line: "Arf! Did you feed your fish today?"),
        Creature(emoji: "🪼", name: "Jelly", x: 4200, y: 300, size: 90, line: "Shhh… I glow at bedtime.", drift: 25),
        Creature(emoji: "🐳", name: "Whale", x: 4900, y: 340, size: 190, line: "Ooooo… sing with me, little ones!", drift: 60),
        Creature(emoji: "🦞", name: "Lobster", x: 5400, y: 700, size: 80, line: "Always put your things back, that's my rule!", facesLeft: false, drift: 15),
        Creature(emoji: "🐠", name: "Stripy fish", x: 5900, y: 450, size: 70, line: "We always swim together. Friends do!"),
    ]

    static let treasures: [Treasure] = [
        Treasure(emoji: "🐚", name: "shell", x: 650, y: 730),
        Treasure(emoji: "🦪", name: "pearl", x: 1250, y: 620),
        Treasure(emoji: "⭐️", name: "starfish", x: 1850, y: 740),
        Treasure(emoji: "💎", name: "sea glass", x: 2450, y: 450),
        Treasure(emoji: "🦪", name: "pearl", x: 3050, y: 700),
        Treasure(emoji: "🍾", name: "message in a bottle", x: 3500, y: 300),
        Treasure(emoji: "🐚", name: "shell", x: 4000, y: 720),
        Treasure(emoji: "🪙", name: "old coin", x: 4600, y: 690),
        Treasure(emoji: "🦪", name: "pearl", x: 5200, y: 480),
        Treasure(emoji: "🪸", name: "coral piece", x: 6000, y: 730),
    ]

    var diver = CGPoint(x: 300, y: 420)
    var target = CGPoint(x: 300, y: 420)
    var facingLeft = false
    var buddies: [CGPoint] = []
    var buddyLeft: [Bool] = []
    var camera: CGFloat = 0
    var found: Set<Int> = []
    var talk: [Talk] = []
    var sparkles: [Sparkle] = []
    var tired = false

    @ObservationIgnored private var size = CGSize(width: 1194, height: 834)
    @ObservationIgnored private var lastTick = Date.now
    @ObservationIgnored private var started = Date.now
    @ObservationIgnored private var nextChat = Date.now.addingTimeInterval(4)
    @ObservationIgnored private var chats = 0
    @ObservationIgnored private var turtleThanked = false
    @ObservationIgnored private weak var game: GameState?
    @ObservationIgnored private var names: [String] = []

    func setup(game: GameState, companions: [Fish], size: CGSize) {
        self.game = game
        self.size = size
        names = companions.map(\.name)
        buddies = companions.indices.map { CGPoint(x: 160 - CGFloat($0) * 110, y: 380 + CGFloat($0) * 100) }
        buddyLeft = companions.map { _ in false }
        started = .now
        lastTick = .now
        say(.buddy(0), "Yay, a walk! Stay close, \(game.childName)!")
    }

    func creaturePoint(_ i: Int, t: Double) -> CGPoint {
        let c = Self.creatures[i]
        return CGPoint(x: c.x + CGFloat(sin(t * 0.4 + Double(i))) * c.drift, y: c.y + CGFloat(sin(t * 0.9 + Double(i) * 2)) * 14)
    }

    func anchor(for who: Who, t: Double) -> CGPoint {
        switch who {
        case .buddy(let i): return i < buddies.count ? buddies[i] : diver
        case .creature(let i): return creaturePoint(i, t: t)
        case .diver: return diver
        }
    }

    func step(_ now: Date) {
        let dt = CGFloat(min(0.05, max(0, now.timeIntervalSince(lastTick))))
        lastTick = now
        guard dt > 0 else { return }
        let t = now.timeIntervalSinceReferenceDate

        // You swim towards your finger.
        let v = CGPoint(x: target.x - diver.x, y: target.y - diver.y)
        let d = hypot(v.x, v.y)
        if d > 4 {
            let s = min(d, 320 * dt)
            diver.x += v.x / d * s
            diver.y += v.y / d * s
            if v.x < -2 { facingLeft = true } else if v.x > 2 { facingLeft = false }
        }
        diver.x = min(Self.worldWidth - 100, max(100, diver.x))
        diver.y = min(size.height - 150, max(170, diver.y))

        // Your fish follow behind you, a little lazy, like a pet on a lead.
        for i in buddies.indices {
            let behind: CGFloat = facingLeft ? 1 : -1
            let want = CGPoint(x: diver.x + behind * (140 + 120 * CGFloat(i)),
                               y: diver.y + (i == 0 ? -60 : 70) + CGFloat(sin(t * 2 + Double(i))) * 14)
            let k = min(1, dt * (2.4 - CGFloat(i) * 0.5))
            buddyLeft[i] = want.x < buddies[i].x - 2 ? true : (want.x > buddies[i].x + 2 ? false : buddyLeft[i])
            buddies[i].x += (want.x - buddies[i].x) * k
            buddies[i].y += (want.y - buddies[i].y) * k
        }

        // The camera follows you.
        let camTarget = min(Self.worldWidth - size.width, max(0, diver.x - size.width * 0.45))
        camera += (camTarget - camera) * min(1, dt * 3)

        // Treasure!
        for (i, tr) in Self.treasures.enumerated() where !found.contains(i) {
            if hypot(tr.x - diver.x, tr.y - diver.y) < 85 { collect(i, now: now) }
        }

        // Chatter and reminders
        if now >= nextChat {
            chatter(now: now)
            nextChat = now.addingTimeInterval(13)
        }
        if !tired && now.timeIntervalSince(started) > 180 {
            tired = true
            say(.buddy(0), "*yawn* I'm getting sleepy… shall we swim home?")
        }
        talk.removeAll { $0.until < now }
        sparkles.removeAll { now.timeIntervalSince($0.at) > 1.3 }
    }

    func tap(_ p: CGPoint) {
        let t = Date.now.timeIntervalSinceReferenceDate
        var best: (Int, CGFloat)?
        for i in Self.creatures.indices {
            let c = creaturePoint(i, t: t)
            let d = hypot(c.x - p.x, c.y - p.y)
            if d < Self.creatures[i].size * 0.9, d < (best?.1 ?? .infinity) { best = (i, d) }
        }
        guard let (i, _) = best else { return }
        SoundPlayer.shared.play(.bubble, volume: 0.6)
        if i == 0 && turtleThanked {
            say(.creature(0), "Thank you again for my pearls, dear! 💛")
        } else {
            say(.creature(i), Self.creatures[i].line)
        }
        let replies = ["Hi, \(Self.creatures[i].name)!", "Wow, a \(Self.creatures[i].name.lowercased())!", "Nice to meet you!"]
        say(.buddy(buddies.count > 1 ? 1 : 0), replies[i % replies.count], delay: 2.4)
    }

    private func collect(_ i: Int, now: Date) {
        found.insert(i)
        let tr = Self.treasures[i]
        sparkles.append(Sparkle(point: CGPoint(x: tr.x, y: tr.y), at: now))
        game?.addOceanFind(tr.emoji)
        SoundPlayer.shared.play(.sparkle, volume: 0.7)
        if tr.emoji == "🍾" {
            say(.diver, bottleMessage())
            return
        }
        say(.buddy(0), "You found a \(tr.name)! It's a sticker now ✨")
        let pearls = Self.treasures.indices.filter { Self.treasures[$0].emoji == "🦪" }
        if !turtleThanked && pearls.allSatisfy(found.contains) {
            turtleThanked = true
            game?.completeQuest(.pearls)
            game?.addOceanFind("🐢")
            say(.creature(0), "My 3 pearls! You found them all! Thank you, kind friend! 💛", delay: 2.0)
        }
    }

    private func bottleMessage() -> String {
        guard let game else { return "A message: \"Be kind today!\"" }
        let today = game.today()
        if let job = game.activeJobs.first(where: { !today.tasksDone.contains($0.id) }) {
            return "A message in a bottle: \"Don't forget: \(job.emoji) \(job.title)!\""
        }
        return ["A message: \"You are a great fish-keeper!\"", "A message: \"Drink some water and smile!\""][found.count % 2]
    }

    private func chatter(now: Date) {
        guard let game else { return }
        chats += 1
        let name = game.childName
        let today = game.today()
        var lines: [String] = []
        if let job = game.activeJobs.first(where: { !today.tasksDone.contains($0.id) }) {
            lines.append("After our walk, shall we do \(job.title.lowercased()) together? \(job.emoji)")
        }
        if !today.done.contains(.dinner) && !today.done.contains(.breakfast) {
            lines.append("My tummy is rumbling… food when we get home?")
        }
        lines += ["I love walking with you, \(name)!", "The ocean is SO big!", "Look, treasure sparkles! Let's find them!",
                  "Stay close to me!", "I'm a good swimmer, aren't I?"]
        let nearest = Self.creatures.indices.min { abs(Self.creatures[$0].x - diver.x) < abs(Self.creatures[$1].x - diver.x) }
        if let n = nearest, abs(Self.creatures[n].x - diver.x) < 500 {
            lines.append("Let's say hi to the \(Self.creatures[n].name.lowercased())! Tap them!")
        }
        say(.buddy(0), lines[chats % lines.count])
        if buddies.count > 1 {
            let replies = ["Me too!", "Hee hee, yes!", "Race you there!", "Wait for me!", "Good idea, \(names.first ?? "friend")!"]
            say(.buddy(1), replies[chats % replies.count], delay: 2.6)
        }
    }

    private func say(_ who: Who, _ text: String, delay: Double = 0) {
        if case .buddy(let i) = who, i >= max(1, buddies.count) { return }
        let line = Talk(who: who, text: text, until: .now.addingTimeInterval(delay + 3.6))
        if delay == 0 {
            talk.removeAll { $0.who == who }
            talk.append(line)
        } else {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard let self else { return }
                self.talk.removeAll { $0.who == who }
                self.talk.append(Talk(who: who, text: text, until: .now.addingTimeInterval(3.6)))
            }
        }
    }
}

/// The ocean behind everything: light, far rocks, kelp and sand, moving at
/// different speeds so it feels deep.
private struct OceanBackdrop: View {
    var camera: CGFloat
    var t: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0x8FE3F5), Color(hex: 0x2B9AC8), Color(hex: 0x0F4E7A)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            // Light rays
            for i in 0..<7 {
                let x = (CGFloat(i) * 300 - camera * 0.15).truncatingRemainder(dividingBy: w + 300) + (camera * 0.15 > CGFloat(i) * 300 ? w + 300 : 0) - 150
                var ray = Path()
                ray.move(to: CGPoint(x: x, y: 0)); ray.addLine(to: CGPoint(x: x + 90, y: 0))
                ray.addLine(to: CGPoint(x: x + 260 + CGFloat(sin(t * 0.5 + Double(i))) * 30, y: h)); ray.addLine(to: CGPoint(x: x + 80, y: h))
                ctx.fill(ray, with: .color(.white.opacity(0.07)))
            }
            // Far rocks
            for i in 0..<30 {
                let x = CGFloat(i) * 360 - camera * 0.35
                guard x > -400, x < w + 400 else { continue }
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: h - 260 - CGFloat(i % 3) * 40, width: 420, height: 300)), with: .color(Color(hex: 0x0E5F86).opacity(0.6)))
            }
            // Kelp
            for i in 0..<60 {
                let x = CGFloat(i) * 210 + CGFloat(i % 3) * 40 - camera * 0.7
                guard x > -100, x < w + 100 else { continue }
                var kelp = Path()
                let base = CGPoint(x: x, y: h - 60)
                kelp.move(to: base)
                let tall = 240 + CGFloat((i * 37) % 160)
                for k in 1...8 {
                    let f = CGFloat(k) / 8
                    kelp.addLine(to: CGPoint(x: base.x + CGFloat(sin(t * 1.2 + Double(i) + Double(f) * 3)) * 22 * f, y: base.y - tall * f))
                }
                ctx.stroke(kelp, with: .color(Color(hex: i % 2 == 0 ? 0x2E8B57 : 0x3FA66B)), style: StrokeStyle(lineWidth: 16, lineCap: .round, lineJoin: .round))
            }
            // Sand and coral
            var sand = Path()
            sand.move(to: CGPoint(x: 0, y: h))
            var x: CGFloat = 0
            while x <= w + 30 {
                sand.addLine(to: CGPoint(x: x, y: h - 90 + CGFloat(sin(Double(x + camera) / 120)) * 14))
                x += 30
            }
            sand.addLine(to: CGPoint(x: w, y: h)); sand.closeSubpath()
            ctx.fill(sand, with: .color(Theme.sand))
            for i in 0..<20 {
                let cx = CGFloat(i) * 330 + 120 - camera
                guard cx > -100, cx < w + 100 else { continue }
                ctx.draw(Text(["🪸", "🌿", "🪨", "🐚"][i % 4]).font(.system(size: 64)), at: CGPoint(x: cx, y: h - 100))
            }
            // Floating specks
            for i in 0..<50 {
                let sx = (CGFloat((i * 211) % 1400) - camera * 0.9).truncatingRemainder(dividingBy: w)
                let px = sx < 0 ? sx + w : sx
                let py = CGFloat((i * 97) % Int(max(1, h))) + CGFloat(sin(t + Double(i))) * 8
                ctx.fill(Path(ellipseIn: CGRect(x: px, y: py, width: 4, height: 4)), with: .color(.white.opacity(0.5)))
            }
        }
    }
}

/// You, in your diving suit.
private struct DiverView: View {
    let initial: String
    var t: Double

    var body: some View {
        ZStack {
            // Air tank
            RoundedRectangle(cornerRadius: 10).fill(Theme.rock)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: 70, height: 26).offset(x: -10, y: -34)
            // Flippers
            Capsule().fill(Theme.coral).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: 48, height: 18).rotationEffect(.degrees(sin(t * 7) * 22)).offset(x: -78, y: -10)
            Capsule().fill(Theme.coral).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: 48, height: 18).rotationEffect(.degrees(-sin(t * 7) * 22)).offset(x: -78, y: 12)
            // Suit
            Capsule().fill(Theme.sunshine).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 4))
                .frame(width: 130, height: 62)
            // Helmet
            Circle().fill(Color(hex: 0xBFEFFF)).overlay(Circle().strokeBorder(Theme.ink, lineWidth: 4))
                .overlay(Text(initial.isEmpty ? "🙂" : initial).font(Theme.font(28)).foregroundStyle(Theme.ink))
                .overlay(Circle().trim(from: 0.6, to: 0.8).stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round)).padding(8))
                .frame(width: 72, height: 72).offset(x: 62)
        }
        .frame(width: 220, height: 120)
    }
}

/// A postcard from the walk, saved into the Scrapbook.
private struct OceanPostcard: View {
    let companions: [Fish]
    let finds: [String]
    let name: String
    let date: Date

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x8FE3F5), Color(hex: 0x1E6F9F)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 14) {
                Text("Greetings from the Ocean! 🌊").font(Theme.font(34)).foregroundStyle(.white)
                HStack(spacing: 30) {
                    ForEach(companions) { FishPortrait(fish: $0, width: 170) }
                }
                Text(finds.isEmpty ? "🐚 🌿 🫧" : finds.joined(separator: " ")).font(.system(size: 40))
                Text("\(name)'s ocean walk · \(date.formatted(date: .abbreviated, time: .omitted))")
                    .font(Theme.font(20, .bold)).foregroundStyle(.white)
            }
            .padding(30)
        }
        .frame(width: 800, height: 500)
        .clipShape(RoundedRectangle(cornerRadius: 30))
    }
}

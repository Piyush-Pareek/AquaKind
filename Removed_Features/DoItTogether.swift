import SwiftUI

/// "Let's do it together!" While the child does a real home job, their fish
/// does a matching job in its own tank: tidying rubbish, watering its tank
/// garden, fluffing its shell bed, setting its pebble table. A timer keeps
/// them company, and the fish cheers now and then. The child taps "I did it!"
/// and a grown-up checks it as usual (no coins for chores).
struct DoItTogether: View {
    let task: HomeTask
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 5
    @State private var started: Date?
    @State private var finishedAt: Date?
    @State private var line = ""
    @State private var lastCheer = Date.distantPast
    @State private var cheers = 0
    @State private var speaker = FishSpeaker()

    private var chore: FishChore { FishChore.matching(task.title) }
    private var fish: Fish? { game.bubbles ?? game.fishInTank.first }
    private var name: String { game.childName.isEmpty ? "friend" : game.childName }
    private var alreadyDone: Bool { game.today().tasksDone.contains(task.id) }

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date
            let p = progress(now)
            ZStack {
                LinearGradient(colors: [Theme.waterTop, Theme.waterDeep], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                VStack(spacing: 18) {
                    header
                    tank(p: p, now: now)
                        .frame(width: 900, height: 470)
                        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(Theme.ink, lineWidth: 5))
                    controls(p: p, now: now)
                }
                .padding(30)
            }
            .onChange(of: Int(now.timeIntervalSinceReferenceDate)) { _, _ in cheerIfTime(now: now, p: p) }
        }
        .statusBarHidden()
        .onDisappear { speaker.stop() }
    }

    // MARK: Parts

    private var header: some View {
        HStack {
            Button { dismiss() } label: { Label("Back", systemImage: "chevron.backward") }
                .buttonStyle(.chunkySecondary)
            Spacer()
            VStack(spacing: 2) {
                Text("Let's do it together!").font(Theme.font(34))
                Text("You: \(task.emoji) \(task.title)   ·   \(fish?.name ?? "Bubbles"): \(chore.emoji) \(chore.fishJob)")
                    .font(Theme.font(18, .bold))
            }
            .foregroundStyle(Theme.ink)
            Spacer()
            Color.clear.frame(width: 120, height: 10)
        }
    }

    private func tank(p: Double, now: Date) -> some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let spots = chore.items.indices.map { i in
                CGPoint(x: w * (0.15 + 0.7 * CGFloat(i) / CGFloat(max(1, chore.items.count - 1))), y: h * (i % 2 == 0 ? 0.78 : 0.68))
            }
            let doneCount = finishedAt != nil ? chore.items.count : min(chore.items.count, Int(p * Double(chore.items.count + 1)))
            let t = now.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(colors: [Theme.waterTop, Theme.waterMid, Theme.waterDeep], startPoint: .top, endPoint: .bottom)
                Rectangle().fill(Theme.sand).frame(height: h * 0.2).frame(maxHeight: .infinity, alignment: .bottom)
                // The fish's own job: each thing changes when the fish reaches it.
                ForEach(chore.items.indices, id: \.self) { i in
                    let done = i < doneCount
                    Text(done ? chore.doneItems[i] : chore.items[i])
                        .font(.system(size: done ? 64 : 56))
                        .scaleEffect(done ? 1.1 : 1)
                        .opacity(done && chore.doneItems[i].isEmpty ? 0 : 1)
                        .position(spots[i])
                        .animation(.spring(duration: 0.5), value: done)
                }
                if let bin = chore.bin { Text(bin).font(.system(size: 70)).position(x: w * 0.92, y: h * 0.74) }
                // The fish swims from one job to the next.
                let target = doneCount < spots.count ? spots[doneCount] : CGPoint(x: w * 0.5, y: h * 0.4)
                let from = doneCount > 0 && doneCount - 1 < spots.count ? spots[doneCount - 1] : CGPoint(x: w * 0.1, y: h * 0.35)
                let wobble = CGFloat(sin(t * 2)) * 10
                let pos = CGPoint(x: (from.x + target.x) / 2 + (target.x - from.x) / 2 * CGFloat(sin(t * 0.8)),
                                  y: min(target.y, from.y) - 80 + wobble)
                if let fish {
                    FishPortrait(fish: fish, width: 190)
                        .scaleEffect(x: target.x < from.x ? -1 : 1)
                        .rotationEffect(.degrees(finishedAt != nil ? sin(t * 8) * 12 : 0))
                        .position(started == nil && finishedAt == nil ? CGPoint(x: w * 0.5, y: h * 0.42 + wobble) : pos)
                }
                if !line.isEmpty {
                    SpeechBubble(text: line, fontSize: 20)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 520)
                        .position(x: w * 0.5, y: h * 0.13)
                }
                if finishedAt != nil {
                    Text("🎉 ⭐️ 🎉").font(.system(size: 70)).position(x: w * 0.5, y: h * 0.55)
                }
            }
        }
    }

    @ViewBuilder
    private func controls(p: Double, now: Date) -> some View {
        if alreadyDone && finishedAt == nil {
            VStack(spacing: 10) {
                Text("You already did this one today! A grown-up will check ✓").font(Theme.font(22))
                Button("Back to my tank") { dismiss() }.buttonStyle(.chunky)
            }
        } else if finishedAt != nil {
            VStack(spacing: 10) {
                Text("We did it together! A grown-up will check ✓").font(Theme.font(24))
                Button("Back to my tank") { dismiss() }.buttonStyle(.chunky)
            }
        } else if started == nil {
            VStack(spacing: 12) {
                Text("How long shall we take?").font(Theme.font(22))
                HStack(spacing: 12) {
                    ForEach([2, 5, 10], id: \.self) { m in
                        Button { minutes = m } label: {
                            Text("\(m) min").font(Theme.font(22))
                                .padding(.horizontal, 22).frame(height: 54)
                                .background(Capsule().fill(minutes == m ? Theme.sunshine : Theme.cream))
                                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { start() } label: { Label("Let's go!", systemImage: "figure.2.and.child.holdinghands") }
                        .buttonStyle(.chunky)
                }
            }
        } else {
            HStack(spacing: 24) {
                ZStack {
                    Circle().stroke(Theme.ink.opacity(0.15), lineWidth: 14)
                    Circle().trim(from: 0, to: p).stroke(Theme.sunshine, style: StrokeStyle(lineWidth: 14, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(timeLeft(now)).font(Theme.font(26))
                }
                .frame(width: 110, height: 110)
                Button { finish() } label: { Label("I did it!", systemImage: "checkmark.circle.fill") }
                    .buttonStyle(.chunky)
            }
            .foregroundStyle(Theme.ink)
        }
    }

    // MARK: Logic

    private func progress(_ now: Date) -> Double {
        if finishedAt != nil { return 1 }
        guard let started else { return 0 }
        return min(1, now.timeIntervalSince(started) / Double(minutes * 60))
    }

    private func timeLeft(_ now: Date) -> String {
        guard let started else { return "" }
        let left = max(0, Double(minutes * 60) - now.timeIntervalSince(started))
        if left == 0 { return "Done?" }
        return String(format: "%d:%02d", Int(left) / 60, Int(left) % 60)
    }

    private func start() {
        started = .now
        lastCheer = .now
        let text = "\(name), let's do it together! You do \(task.title.lowercased()), and I'll \(chore.fishJob.lowercased())!"
        line = text
        speaker.say(text)
        SoundPlayer.shared.play(.whoosh)
    }

    private func cheerIfTime(now: Date, p: Double) {
        guard started != nil, finishedAt == nil, now.timeIntervalSince(lastCheer) > 22 else { return }
        lastCheer = now
        cheers += 1
        let lines = [
            "You're doing great, \(name)!",
            "Look, I've done some of mine! How about you?",
            "Race you! Who finishes first? 🏁",
            "Keep going! We're a team!",
            "Almost there, \(name)!",
            "Tap \"I did it!\" when you're done!",
        ]
        let text = p >= 1 ? "Time's up! Did you finish? Tap \"I did it!\"" : lines[cheers % lines.count]
        line = text
        speaker.say(text)
        SoundPlayer.shared.play(.bubble, volume: 0.4)
    }

    private func finish() {
        game.childDidTask(task.id)
        finishedAt = .now
        let text = "Yay! We did it together, \(name)! A grown-up will check."
        line = text
        speaker.say(text)
        SoundPlayer.shared.play(.yay)
    }
}

/// The fish's own job, matching the child's.
struct FishChore {
    var emoji: String
    var fishJob: String
    var items: [String]
    /// What each thing becomes ("" = it goes in the bin).
    var doneItems: [String]
    var bin: String?

    static func matching(_ title: String) -> FishChore {
        let t = title.lowercased()
        if t.contains("plant") || t.contains("water") || t.contains("garden") {
            return FishChore(emoji: "🌱", fishJob: "Water my tank garden", items: ["🌱", "🌱", "🌱", "🌱"], doneItems: ["🌿", "🌷", "🌿", "🌻"], bin: nil)
        }
        if t.contains("bed") {
            return FishChore(emoji: "🐚", fishJob: "Make my shell bed", items: ["🪨", "🍂", "🪨", "🐚"], doneItems: ["", "", "", "🛏️"], bin: "🧺")
        }
        if t.contains("table") || t.contains("dish") || t.contains("plate") || t.contains("cook") {
            return FishChore(emoji: "🍽️", fishJob: "Set my pebble table", items: ["🪨", "🪨", "🪨", "🪨"], doneItems: ["🍽️", "🥄", "🍽️", "🥤"], bin: nil)
        }
        if t.contains("pet") || t.contains("feed") {
            return FishChore(emoji: "🦐", fishJob: "Feed my snail friend", items: ["🐌", "🐌", "🐌"], doneItems: ["🐌💚", "🐌💚", "🐌💚"], bin: nil)
        }
        if t.contains("light") {
            return FishChore(emoji: "💡", fishJob: "Switch off my tank lights", items: ["💡", "💡", "💡"], doneItems: ["🌙", "🌙", "🌙"], bin: nil)
        }
        // Tidying: toys, shoes, clothes, laundry, room, bottle, shopping…
        return FishChore(emoji: "🧹", fishJob: "Tidy the rubbish in my tank", items: ["🥫", "🍂", "🧦", "🪀", "🍂"], doneItems: ["", "", "", "", ""], bin: "🗑️")
    }
}

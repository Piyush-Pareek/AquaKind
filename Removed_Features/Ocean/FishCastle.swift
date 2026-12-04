import SwiftUI

// The fish castle: tap the castle in your tank and it opens like a
// dollhouse, with a room for every fish. Rooms open with the chapters.
// (The Coral Colony that used to live here was removed with Ocean Walk;
// it is in Removed_Features/Ocean.)

// MARK: - The castle, like a dollhouse

struct FishCastleView: View {
    /// The little castle in your tank, or the grand one in the Coral Colony.
    var grand = false
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var open: CastleRoom?

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(colors: grand ? [Color(hex: 0x0E3B66), Color(hex: 0x06162B)] : [Theme.waterTop, Theme.waterDeep],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                VStack(spacing: 10) {
                    header
                    castle(t: t)
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 20)
                if let open {
                    RoomDetail(room: open, rooms: rooms) { self.open = nil }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
        }
        .statusBarHidden()
        .animation(.spring(duration: 0.35), value: open?.id)
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: { Label("Back", systemImage: "chevron.left") }.buttonStyle(.chunkySecondary)
            Spacer()
            Text(grand ? "🏰 The Grand Fish Castle" : "🏰 \(game.bubbles?.name ?? "Bubbles")'s Castle")
                .font(Theme.font(32)).foregroundStyle(.white).shadow(color: Theme.ink, radius: 0, x: 2, y: 2)
            Spacer()
            Text("Tap a room").font(Theme.font(17, .bold)).foregroundStyle(.white.opacity(0.9))
        }
        .padding(.top, 20)
    }

    var rooms: [CastleRoom] { CastleRoom.all(for: game, grand: grand) }

    private func castle(t: Double) -> some View {
        let list = rooms
        return VStack(spacing: 0) {
            // Towers and flags
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(0..<5, id: \.self) { i in
                    VStack(spacing: 0) {
                        Text("🚩").font(.system(size: 26)).rotationEffect(.degrees(sin(t * 3 + Double(i)) * 8))
                        Triangle().fill(Color(hex: 0xC8553D)).frame(width: 70, height: 46)
                        Rectangle().fill(Color(hex: 0xE8DCC4)).frame(width: 56, height: i % 2 == 0 ? 50 : 26)
                            .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(list) { room in
                    RoomCell(room: room, residents: residents(of: room, in: list), t: t)
                        .onTapGesture {
                            guard room.isOpen else { return }
                            open = room
                            SoundPlayer.shared.play(.bubble, volume: 0.5)
                        }
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 22).fill(Color(hex: 0xE8DCC4)))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.ink, lineWidth: 4))
        }
    }

    private func residents(of room: CastleRoom, in list: [CastleRoom]) -> [Fish] {
        game.data.fish.filter { CastleRoom.whereIs($0, rooms: list, game: game).id == room.id }
    }
}

/// One room of the castle.
struct CastleRoom: Identifiable, Equatable {
    enum Kind: Equatable { case bedroom(Fish.ID), tv, kitchen, play, treasure, garden, ballroom }

    let id: String
    let kind: Kind
    let title: String
    let wall: Color
    let furniture: [String]
    let opensIn: Int
    let isOpen: Bool

    static func all(for game: GameState, grand: Bool) -> [CastleRoom] {
        let ch = game.chapter
        var rooms = game.data.fish.prefix(grand ? 8 : 4).map { f in
            CastleRoom(id: "bed-\(f.id)", kind: .bedroom(f.id), title: "\(f.name)'s room", wall: Color(hex: 0xFFD6E0),
                       furniture: ["🛏️", "🪔", "🖼️"], opensIn: 1, isOpen: true)
        }
        // Chapter 3: Mumma's room is ready and waiting before she arrives.
        if ch >= 3 && !game.hasMumma {
            rooms.append(CastleRoom(id: "bed-mumma", kind: .bedroom(GameRules.mummaID), title: "Mumma's room (waiting)",
                                    wall: Color(hex: 0xFFE3EC), furniture: ["🛏️", "💌", "🌸"], opensIn: 3, isOpen: true))
        }
        func room(_ id: String, _ kind: Kind, _ title: String, _ wall: UInt32, _ items: [String], _ f: GameRules.Feature) -> CastleRoom {
            CastleRoom(id: id, kind: kind, title: title, wall: Color(hex: wall), furniture: items, opensIn: f.chapter, isOpen: ch >= f.chapter)
        }
        rooms.append(room("tv", .tv, "TV room", 0xCFE8FF, ["📺", "🛋️", "🍿"], .tvRoom))
        rooms.append(room("kitchen", .kitchen, "Kitchen", 0xFFF1C1, ["🍳", "🥣", "🫖"], .kitchen))
        rooms.append(room("play", .play, "Play room", 0xD8F5D0, ["⚽️", "🧸", "🪀"], .playRoom))
        rooms.append(room("treasure", .treasure, "Treasure room", 0xFFE3B3, ["🧰", "💎", "🪙"], .treasureRoom))
        rooms.append(room("garden", .garden, "Night garden", 0x2B2F5E, ["🌙", "🪼", "🌿"], .nightGarden))
        rooms.append(room("ballroom", .ballroom, "Festival ballroom", 0xF4D1FF, ["🪩", "🎉", "🎶"], .ballroom))
        return rooms
    }

    /// Where a fish is right now: in bed at night; by day it depends on
    /// what it's like (playful fish in the play room, sleepy ones on the sofa…).
    static func whereIs(_ fish: Fish, rooms: [CastleRoom], game: GameState) -> CastleRoom {
        let bed = rooms.first { $0.kind == .bedroom(fish.id) } ?? rooms[0]
        if game.isNight() { return bed }
        func open(_ k: Kind) -> CastleRoom? { rooms.first { $0.kind == k && $0.isOpen } }
        switch fish.traits {
        case .playful: return open(.play) ?? open(.tv) ?? bed
        case .curious: return open(.kitchen) ?? open(.treasure) ?? bed
        case .bossy: return open(.tv) ?? bed
        case .sleepy: return open(.tv) ?? bed
        case .shy: return open(.treasure) ?? bed
        }
    }
}

private struct RoomCell: View {
    let room: CastleRoom
    let residents: [Fish]
    let t: Double

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(room.wall)
            VStack(spacing: 0) {
                Spacer()
                Rectangle().fill(Color(hex: 0xC9A27A)).frame(height: 18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            HStack(spacing: 6) {
                ForEach(room.furniture, id: \.self) { Text($0).font(.system(size: 30)) }
            }
            .offset(y: 18)
            HStack(spacing: -20) {
                ForEach(residents.prefix(3)) { f in
                    FishPortrait(fish: f, width: 64)
                        .offset(y: CGFloat(sin(t * 2 + Double(f.name.count))) * 4)
                }
            }
            .offset(y: -14)
            VStack {
                Text(room.title).font(Theme.font(14, .heavy)).foregroundStyle(room.kind == .garden ? .white : Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 8).padding(.top, 6)
                Spacer()
            }
            if !room.isOpen {
                RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.55))
                VStack(spacing: 4) {
                    Image(systemName: "lock.fill").font(.system(size: 24, weight: .bold))
                    Text("Chapter \(room.opensIn)").font(Theme.font(15, .bold))
                }
                .foregroundStyle(.white)
            }
        }
        .frame(height: 128)
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: 3))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(room.isOpen ? room.title : "\(room.title), opens in chapter \(room.opensIn)")
    }
}

/// A room, up close: who's there, what they say, and something to do.
private struct RoomDetail: View {
    let room: CastleRoom
    let rooms: [CastleRoom]
    var onClose: () -> Void
    @Environment(GameState.self) private var game
    @State private var line = ""
    @State private var channel = 0
    @State private var acted = Date.distantPast

    private var residents: [Fish] { game.data.fish.filter { CastleRoom.whereIs($0, rooms: rooms, game: game).id == room.id } }
    private var owner: Fish? {
        if case .bedroom(let id) = room.kind { return game.data.fish.first { $0.id == id } }
        return nil
    }
    private var speaker: Fish? { owner ?? residents.first ?? game.bubbles }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture(perform: onClose)
            VStack(spacing: 16) {
                HStack {
                    Text(room.title).font(Theme.font(30))
                    Spacer()
                    Button(action: onClose) { Image(systemName: "xmark.circle.fill").font(.system(size: 32)) }.buttonStyle(.plain)
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 24).fill(room.wall)
                    VStack { Spacer(); Rectangle().fill(Color(hex: 0xC9A27A)).frame(height: 50) }
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    HStack(spacing: 30) { ForEach(room.furniture, id: \.self) { Text($0).font(.system(size: 80)) } }
                        .offset(y: 60)
                    if room.kind == .tv { tvScreen.offset(x: -40, y: -60) }
                    if room.kind == .treasure { treasures.offset(y: -70) }
                    HStack(spacing: 20) {
                        ForEach(residents.isEmpty ? [speaker].compactMap { $0 } : residents) { f in
                            FishPortrait(fish: f, width: 150)
                                .rotationEffect(.degrees(Date.now.timeIntervalSince(acted) < 1 ? 360 : 0))
                                .animation(.spring(duration: 0.8), value: acted)
                        }
                    }
                    .offset(y: room.kind == .tv ? 40 : -10)
                    if !line.isEmpty {
                        SpeechBubble(text: line, fontSize: 20)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 520)
                            .frame(maxHeight: .infinity, alignment: .top)
                            .padding(.top, 14)
                    }
                }
                .frame(height: 430)
                .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.ink, lineWidth: 4))
                Button(action: act) { Label(actionTitle, systemImage: "hand.tap.fill") }.buttonStyle(.chunky)
            }
            .foregroundStyle(Theme.ink)
            .padding(26)
            .frame(maxWidth: 900)
            .chunkyCard(cornerRadius: 34, shadow: 8)
        }
        .onAppear { line = greeting }
    }

    private var greeting: String {
        let name = game.childName
        switch room.kind {
        case .bedroom: return "Welcome to my room, \(name)! This is where I sleep after a busy day."
        case .tv: return "Shh, our favourite show is on! Want to change the channel?"
        case .kitchen: return "We're cooking! A tiny pinch is a whole meal for a fish."
        case .play: return "Play with us! Ball, yo-yo, teddy…"
        case .treasure: return "All our treasures are kept safe here."
        case .garden: return "The jellyfish light up our garden at night. So pretty!"
        case .ballroom: return "This is where the Big Fish Festival happens! Let's dance!"
        }
    }

    private var actionTitle: String {
        switch room.kind {
        case .bedroom: "Tuck in 🌙"
        case .tv: "Change channel 📺"
        case .kitchen: "Cook a snack 🍳"
        case .play: "Play ball ⚽️"
        case .treasure: "Polish the treasure ✨"
        case .garden: "Water the sea garden 💧"
        case .ballroom: "Dance! 💃"
        }
    }

    /// Parent mode shows the child's real jobs on "Chore Champions"; the fun
    /// game shows "Tank Stars" (Good Days and streak) instead.
    private var channels: [String] {
        [game.data.parentMode ? "Chore Champions 🏆" : "Tank Stars 🌟", "Ocean Wonders 🐋", "Bubble Cartoons 😂"]
    }

    private var tvScreen: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x1E1E2E)).frame(width: 220, height: 130)
            VStack(spacing: 4) {
                Text(channels[channel % channels.count]).font(Theme.font(16, .heavy)).foregroundStyle(.white)
                if channel % channels.count == 0 && !game.data.parentMode {
                    Text("☀️ \(game.data.goodDays) Good Days")
                        .font(Theme.font(13, .bold)).foregroundStyle(.white).lineLimit(1)
                    Text("🔥 \(game.data.streak)-day streak")
                        .font(Theme.font(13, .bold)).foregroundStyle(.white).lineLimit(1)
                } else if channel % channels.count == 0 {
                    let today = game.today()
                    ForEach(game.data.homeTasks.prefix(2)) { task in
                        Text("\(today.tasksDone.contains(task.id) ? "✅" : "⬜️") \(task.title)")
                            .font(Theme.font(13, .bold)).foregroundStyle(.white).lineLimit(1)
                    }
                    if game.data.homeTasks.isEmpty { Text("No jobs yet!").font(Theme.font(13, .bold)).foregroundStyle(.white) }
                } else {
                    Text(channel % channels.count == 1 ? "🐋🐬🐙" : "🐟💨🫧").font(.system(size: 38))
                }
            }
        }
    }

    private var treasures: some View {
        let finds = Array(Set(game.data.oceanFinds)).sorted()
        return Text(finds.isEmpty ? "Nothing yet." : finds.joined(separator: " "))
            .font(.system(size: finds.isEmpty ? 20 : 40))
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.7)))
    }

    private func act() {
        acted = .now
        SoundPlayer.shared.play(.sparkle, volume: 0.5)
        let name = game.childName
        switch room.kind {
        case .bedroom:
            line = "Night night! Did you brush your teeth too, \(name)? Sleeping on time keeps us both happy."
        case .tv:
            channel += 1
            if channel % channels.count == 0 && !game.data.parentMode {
                line = "Look, it's you on Tank Stars! \(game.data.goodDays) Good Days with us. We all cheered!"
            } else if channel % channels.count == 0 {
                let today = game.today()
                let done = game.data.homeTasks.filter { today.tasksDone.contains($0.id) }.count
                line = game.data.homeTasks.isEmpty ? "Ask a grown-up to add a home job, then you'll be on Chore Champions!"
                    : (done == game.data.homeTasks.count ? "You're today's Chore Champion! We all cheered!"
                       : "Look, it's you on Chore Champions! \(done) of \(game.data.homeTasks.count) jobs done. You can do it!")
            } else {
                line = channel % channels.count == 1 ? "Ooh, whales! They sing to each other." : "Hee hee! This one's so funny!"
            }
        case .kitchen: line = "Done! Just a pinch for each of us. Too much food makes the water dirty."
        case .play: line = "Catch! You're good at this! Tidy the toys away after, okay?"
        case .treasure: line = "Shiny! Every treasure is from a walk we did together."
        case .garden: line = "The sea flowers love fresh water, just like your plants at home!"
        case .ballroom: line = "Spin, spin, spin! This is the best party!"
        }
    }
}

private nonisolated struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

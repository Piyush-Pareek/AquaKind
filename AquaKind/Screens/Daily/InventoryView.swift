import SwiftUI

/// My aquarium things: every fish, plant and decoration, and how much room
/// the tank has. Put things in the tank or store them away.
/// Prototypes: 2-Daily-12a/b/c-inventory.
struct InventoryView: View {
    var onGo: (HomeScreen?) -> Void
    /// Opens Aqua Art (to make a new fish or plant).
    var onAquaArt: () -> Void
    /// Opens something made before in Aqua Art, to change its colours or drawing.
    var onEdit: (ArtEdit) -> Void = { _ in }

    @Environment(GameState.self) private var game
    @State private var tab = Tab.fish
    @State private var noRoom = false
    /// "Delete …?": what's being deleted, and how.
    @State private var deleting: (title: String, action: () -> Void)?
    /// The list of things made in the other aquariums, to bring a copy here.
    @State private var showCopy = false
    /// The guide explains All my things once My things' own tips are seen.
    @AppStorage(FeatureIntro.inventory.key) private var inventoryTipsSeen = false

    /// All my things only makes sense with a second aquarium (a theme one).
    private var hasOtherAquariums: Bool { game.allTanks.count > 1 }

    enum Tab: String, CaseIterable, Identifiable {
        case fish, plants, decor
        var id: String { rawValue }
    }

    var body: some View {
        DailyScaffold(title: "My Creations") {
            HStack(alignment: .top, spacing: 22) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        tabs
                            .guideTarget("invTabs")
                        Spacer(minLength: 0)
                        // Everything from every aquarium, in one place (only
                        // once there's another aquarium to bring things from).
                        if hasOtherAquariums {
                            Button { showCopy = true } label: {
                                Label("All my creations", systemImage: "globe")
                            }
                            .buttonStyle(.chunky)
                            .accessibilityHint("Everything from all your aquariums. Bring a copy of anything here.")
                            .guideTarget("allThings")
                        }
                    }
                    ScrollView {
                        VStack(spacing: 12) {
                            switch tab {
                            case .fish: fishList
                            case .plants: plantList
                            case .decor: decorList
                            }
                        }
                        // Room round the cards, so the ✕ on a card's corner isn't cut off.
                        .padding(.horizontal, 12)
                        .padding(.vertical, 14)
                    }
                    .guideTarget("invList")
                    if noRoom {
                        Text("No room! \(game.spaceUsed) of \(game.spaceTotal) space used. Store something first.")
                            .font(Theme.font(17, .bold))
                            .foregroundStyle(Theme.alertRed)
                    }
                }
                balance
                    .guideTarget("invRoom")
            }
        }
        .animation(.spring(duration: 0.3), value: tab)
        // The first time All my things appears, the guide says what it's for
        // (after My things' own tips, never on top of them).
        .featureIntro(current: inventoryTipsSeen && hasOtherAquariums ? .allThings : nil)
        .sheet(isPresented: $showCopy) {
            CopyFromTanksView { copied in
                // Show the tab the copy landed in.
                tab = copied
                noRoom = false
            }
            .environment(game)
        }
        .alert("Delete \(deleting?.title ?? "this")?", isPresented: Binding(get: { deleting != nil },
                                                                          set: { if !$0 { deleting = nil } })) {
            Button("Delete", role: .destructive) { deleting?.action(); deleting = nil }
            Button("Keep it", role: .cancel) { deleting = nil }
        } message: {
            Text("It goes away for good. You can't get it back.")
        }
    }

    private var tabs: some View {
        HStack(spacing: 6) {
            // Count what each tab lists: bought ones and the ones made in Aqua Art
            // (those live in `data.art`, and used to be left out, so it said 0).
            tabButton(.fish, "Fish (\(game.data.fish.count))")
            tabButton(.plants, "Plants (\(game.data.plants.count + game.data.art.filter { $0.category == .plant }.count))")
            tabButton(.decor, "Decor (\(game.data.decor.count + game.data.art.filter { $0.category == .decor }.count))")
        }
        .padding(5)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
    }

    private func tabButton(_ t: Tab, _ title: String) -> some View {
        Button { tab = t; noRoom = false } label: {
            Text(title)
                .font(Theme.font(18, .bold))
                .padding(.horizontal, 18)
                .frame(height: 42)
                .background(Capsule().fill(tab == t ? Theme.sunshine : .clear))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == t ? .isSelected : [])
    }

    // MARK: Lists

    @ViewBuilder
    private var fishList: some View {
        ForEach(game.data.fish) { fish in
            itemRow(subtitle: "\(fish.traits.emoji) \(fish.traits.title)", title: fish.name,
                    status: fish.isInTank ? "In tank" : "In its pot",
                    onDelete: fish.kind == .bubbles ? nil : { game.removeFish(fish.id) },
                    picture: {
                        if fish.isInTank {
                            FishPortrait(fish: fish, width: 90)
                        } else {
                            RoundPot { FishPortrait(fish: fish, width: 62) }
                        }
                    }) {
                editButton { onEdit(.fish(fish.id)) }
                if fish.kind == .bubbles {
                    Text("Always in the tank").font(Theme.font(14, .bold)).foregroundStyle(Theme.ink.opacity(0.6))
                } else {
                    Button(fish.isInTank ? "Move to pot" : "Put in tank") {
                        noRoom = !game.setInTank(fish: fish.id, !fish.isInTank)
                    }
                    .buttonStyle(.chunkySecondary)
                }
            }
        }
        Button(action: onAquaArt) {
            Label(game.canAddFish ? "Make a new fish in Aqua Art"
                  : "The tank is full! Make room, or make it bigger with stars in Profile",
                  systemImage: game.canAddFish ? "plus.circle.fill" : "lock.fill")
        }
        .buttonStyle(.chunkySecondary)
        .disabled(!game.canAddFish)
    }

    @ViewBuilder
    private var plantList: some View {
        if game.data.plants.isEmpty {
            if game.data.art.allSatisfy({ $0.category != .plant }) {
                emptyNote("No plants yet. Make one in Aqua Art!")
            }
        }
        ForEach(game.data.plants) { plant in
            itemRow(subtitle: "\(plant.kind.space) space\(plant.kind.isHidingPlace ? " · a hiding place" : "")",
                    title: plant.kind.title, status: plant.isInTank ? "In tank" : "In its pot",
                    onDelete: { game.deletePlant(plant.id) },
                    picture: {
                        if plant.isInTank {
                            PlantView(kind: plant.kind, paint: plant.paint, scale: 0.13).frame(width: 90, height: 80)
                        } else {
                            RoundPot { PlantView(kind: plant.kind, paint: plant.paint, scale: 0.1).frame(width: 60, height: 62) }
                        }
                    }) {
                toggle(inTank: plant.isInTank) { game.setInTank(plant: plant.id, $0) }
            }
        }
        artRows(.plant)
        Button(action: onAquaArt) { Label("Make a plant in Aqua Art", systemImage: "leaf.fill") }
            .buttonStyle(.chunkySecondary)
    }

    @ViewBuilder
    private var decorList: some View {
        if game.data.decor.isEmpty {
            if game.data.art.allSatisfy({ $0.category != .decor }) {
                emptyNote("Nothing yet. Make one in Aqua Art, or get one in the story!")
            }
        }
        ForEach(game.data.decor) { item in
            itemRow(subtitle: "\(item.kind.space) space\(item.kind.isHidingPlace ? " · a hiding place" : "")",
                    title: item.kind.title, status: item.inTank ? "In tank" : "Stored",
                    onDelete: { game.deleteDecor(item.id) },
                    picture: { Text(item.kind.emoji).font(.system(size: 50)).frame(width: 90) }) {
                toggle(inTank: item.inTank) { game.setInTank(decor: item.id, $0) }
            }
        }
        artRows(.decor)
        Button(action: onAquaArt) { Label("Make a decoration in Aqua Art", systemImage: "house.fill") }
            .buttonStyle(.chunkySecondary)
    }

    /// Plants and decorations made in Aqua Art (drawn freehand, or a decor outline).
    @ViewBuilder
    private func artRows(_ category: TankArt.Category) -> some View {
        ForEach(game.data.art.filter { $0.category == category }) { item in
            itemRow(subtitle: "1 space · \(item.row.title.lowercased()) of the tank", title: item.title,
                    status: item.inTank ? "In tank" : "Stored",
                    onDelete: { game.deleteArt(item.id) },
                    picture: { TankArtPiece(item: item, height: 72).frame(width: 90, height: 80) }) {
                // Drawn ones can be opened again and changed.
                if item.isFreehand { editButton { onEdit(.art(item.id)) } }
                toggle(inTank: item.inTank) { game.setInTank(art: item.id, $0) }
            }
        }
    }

    private func itemRow<Picture: View, Trailing: View>(
        subtitle: String, title: String, status: String, onDelete: (() -> Void)? = nil,
        @ViewBuilder picture: () -> Picture, @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 16) {
            picture().frame(width: 100, height: 80)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.font(21))
                Text(subtitle).font(Theme.font(14, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
            }
            Spacer()
            Text(status)
                .font(Theme.font(15, .bold))
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(Capsule().fill(status == "In tank" ? Theme.mint.opacity(0.6) : Theme.cream))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(height: 100)
        .chunkyCard(cornerRadius: 22, shadow: 5)
        // A small, quiet ✕ in the corner (deleting isn't something you do often).
        .overlay(alignment: .topTrailing) {
            if let onDelete {
                Button {
                    deleting = (title, onDelete)
                } label: {
                    // A neat white button on the corner, like a sticker: small,
                    // but fully on screen and easy to see.
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(.white))
                        .overlay(Circle().strokeBorder(Theme.ink.opacity(0.35), lineWidth: 2))
                        .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: 12, y: -12)
                .accessibilityLabel("Delete \(title)")
            }
        }
    }

    /// A paintbrush: open it in Aqua Art to change its colours or drawing.
    private func editButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "paintbrush.pointed.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 50, height: 50)
                .background(Circle().fill(Theme.pink))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Edit in Aqua Art")
        .guideTarget("invEdit")
    }

    private func toggle(inTank: Bool, _ set: @escaping (Bool) -> Bool) -> some View {
        Button(inTank ? "Move to pot" : "Put in tank") {
            noRoom = !set(!inTank)
        }
        .buttonStyle(.chunkySecondary)
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .font(Theme.font(19, .bold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .chunkyCard(cornerRadius: 22, shadow: 5)
    }

    // MARK: Balance

    /// How space works, as simply as possible: the tank has a number of
    /// spots; everything in it sits on some; empty spots are room for more.
    private var balance: some View {
        let spots = tankSpots
        let free = max(0, game.spaceTotal - game.spaceUsed)
        return VStack(alignment: .leading, spacing: 14) {
            // No sentences: the picture says it. One thing = one spot.
            HStack {
                Text("Room in my tank").font(Theme.font(24))
                Spacer()
                Text("\(free)")
                    .font(Theme.font(22))
                    .foregroundStyle(free == 0 ? .white : Theme.ink)
                    .frame(minWidth: 40, minHeight: 40)
                    .background(Circle().fill(free == 0 ? Theme.alertRed : Theme.mint))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2.5))
                    .accessibilityLabel("\(free) empty spots")
            }
            // Only what's in the tank (no rows of empty circles); scrolls if it gets long.
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(44), spacing: 8), count: 5), spacing: 8) {
                    ForEach(spots.indices, id: \.self) { i in
                        ZStack {
                            Circle().fill(Theme.paleWater)
                            Circle().strokeBorder(Theme.ink, lineWidth: 2.5)
                            Text(spots[i]).font(.system(size: 24))
                        }
                        .frame(width: 44, height: 44)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 380)
            .fixedSize(horizontal: false, vertical: spots.count <= 30)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.spaceUsed) spots used, \(free) empty")
            Text(spots.count == 1 ? "1 thing in my tank" : "\(spots.count) things in my tank")
                .font(Theme.font(15, .bold))
                .foregroundStyle(Theme.ink.opacity(0.7))
        }
        .padding(22)
        .frame(width: 320, alignment: .leading)
        .chunkyCard(cornerRadius: 28, shadow: 6)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// One picture per thing in the tank (empty spots aren't drawn).
    private var tankSpots: [String] {
        var spots: [String] = []
        for _ in game.fishInTank { spots.append("🐟") }
        for plant in game.data.plants where plant.isInTank { spots.append("🌿") }
        for item in game.data.decor where item.inTank { spots.append(item.kind.emoji) }
        for item in game.data.art where item.inTank {
            spots.append(item.category == .plant ? "🌿" : "🏠")
        }
        return spots
    }

    private func check(_ ok: Bool, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(ok ? Theme.leaf : Theme.amber)
            Text(text).font(Theme.font(16, .bold))
        }
    }
}

/// A little round pot where a fish (or plant) waits outside the tank.
struct RoundPot<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Theme.paleWater, Theme.waterMid], startPoint: .top, endPoint: .bottom))
            content
            Circle()
                .trim(from: 0.55, to: 0.95)
                .stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .padding(8)
        }
        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
        .overlay(alignment: .top) {
            Capsule().fill(Theme.paleWater).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: 56, height: 14)
                .offset(y: -4)
        }
        .frame(width: 84, height: 84)
    }
}

/// One thing from any aquarium, for the global list.
private struct GlobalThing: Identifiable {
    enum Thing {
        case fish(Fish), plant(Plant), decor(Decor), art(TankArt)
    }
    let thing: Thing
    /// The aquarium it's in.
    let tank: TankSave
    /// It's in the aquarium on Home right now.
    let isHere: Bool

    var id: UUID {
        switch thing {
        case .fish(let f): f.id
        case .plant(let p): p.id
        case .decor(let d): d.id
        case .art(let a): a.id
        }
    }

    /// The My things tab it belongs to.
    var tab: InventoryView.Tab {
        switch thing {
        case .fish: .fish
        case .plant: .plants
        case .decor: .decor
        case .art(let a): a.category == .plant ? .plants : .decor
        }
    }

    var title: String {
        switch thing {
        case .fish(let f): f.name
        case .plant(let p): p.kind.title
        case .decor(let d): d.kind.title
        case .art(let a): a.name ?? a.title
        }
    }
}

/// All my things, from every aquarium in one place (a global inventory):
/// every fish, plant and decoration, wherever it lives. Filter by kind, or
/// by aquarium, or see everything at once. "Copy here" puts a copy in the
/// aquarium on Home: a new thing of its own, so changing the copy never
/// changes the original (and the other way round).
private struct CopyFromTanksView: View {
    /// Which tab of My things the copy belongs in.
    var onCopied: (InventoryView.Tab) -> Void
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    /// What was copied just now (a ✓ shows on it for a moment).
    @State private var justCopied: UUID?
    /// nil = every kind.
    @State private var kind: InventoryView.Tab?
    /// nil = every aquarium.
    @State private var tankID: String?

    /// Everything, from every aquarium (this one first, then the others).
    private var everything: [GlobalThing] {
        let here = game.data.activeTank
        let tanks = game.allTanks.sorted { a, b in (a.id == here) && (b.id != here) }
        return tanks.flatMap { tank -> [GlobalThing] in
            let isHere = tank.id == here
            return tank.fish.map { GlobalThing(thing: .fish($0), tank: tank, isHere: isHere) }
                + tank.plants.map { GlobalThing(thing: .plant($0), tank: tank, isHere: isHere) }
                + tank.decor.map { GlobalThing(thing: .decor($0), tank: tank, isHere: isHere) }
                + tank.art.map { GlobalThing(thing: .art($0), tank: tank, isHere: isHere) }
        }
    }

    private var shown: [GlobalThing] {
        everything.filter { (kind == nil || $0.tab == kind) && (tankID == nil || $0.tank.id == tankID) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("🌍 All my creations").font(Theme.font(28))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 32)).frame(width: 48, height: 48)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            Text("Everything from all your aquariums. Tap Copy here to bring a copy into this one. The copy is all yours to change.")
                .font(Theme.font(16, .bold))
                .foregroundStyle(Theme.ink.opacity(0.7))
            // What kind of thing.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("Everything", selected: kind == nil) { kind = nil }
                    chip("🐠 Fish", selected: kind == .fish) { kind = .fish }
                    chip("🌿 Plants", selected: kind == .plants) { kind = .plants }
                    chip("🏰 Decor", selected: kind == .decor) { kind = .decor }
                }
                .padding(2)
            }
            // Which aquarium.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All aquariums", selected: tankID == nil) { tankID = nil }
                    ForEach(game.allTanks.filter { !$0.isEmpty }) { tank in
                        chip("\(tank.emoji) \(tank.id == game.data.activeTank ? "Here" : tank.title)",
                             selected: tankID == tank.id) { tankID = tank.id }
                    }
                }
                .padding(2)
            }
            ScrollView {
                if shown.isEmpty {
                    Text("Nothing here yet.")
                        .font(Theme.font(19, .bold))
                        .frame(maxWidth: .infinity)
                        .padding(40)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 14)], spacing: 14) {
                    ForEach(shown) { item in card(item) }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 10)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(28)
        .background(Theme.cream)
        .presentationDetents([.large])
        .animation(.spring(duration: 0.3), value: kind)
        .animation(.spring(duration: 0.3), value: tankID)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(16, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(Capsule().fill(selected ? Theme.sunshine : .white))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func picture(_ item: GlobalThing) -> some View {
        switch item.thing {
        case .fish(let fish): FishPortrait(fish: fish, width: 110)
        case .plant(let plant): PlantView(kind: plant.kind, paint: plant.paint, scale: 0.15)
        case .decor(let decor): Text(decor.kind.emoji).font(.system(size: 64))
        case .art(let art): TankArtPiece(item: art, height: 90)
        }
    }

    private func copy(_ item: GlobalThing) {
        switch item.thing {
        case .fish(let fish): game.copyHere(fish: fish)
        case .plant(let plant): game.copyHere(plant: plant)
        case .decor(let decor): game.copyHere(decor: decor)
        case .art(let art): game.copyHere(art: art)
        }
        onCopied(item.tab)
    }

    private func card(_ item: GlobalThing) -> some View {
        let done = justCopied == item.id
        return VStack(spacing: 8) {
            picture(item).frame(width: 140, height: 100)
            Text(item.title).font(Theme.font(17)).lineLimit(1).minimumScaleFactor(0.7)
            // Where it lives.
            Text("\(item.tank.emoji) \(item.isHere ? "Here" : item.tank.title)")
                .font(Theme.font(13, .bold))
                .foregroundStyle(Theme.ink.opacity(0.65))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule().fill(item.isHere ? Theme.mint.opacity(0.6) : Theme.paleWater))
            Button {
                copy(item)
                SoundPlayer.shared.play(.sparkle, volume: 0.5)
                withAnimation(.spring(duration: 0.3)) { justCopied = item.id }
            } label: {
                Label(done ? "Copied!" : "Copy here", systemImage: done ? "checkmark" : "plus.square.on.square")
            }
            .buttonStyle(.chunky)
            .accessibilityLabel("Copy \(item.title) here")
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .chunkyCard(cornerRadius: 22, shadow: 5)
    }
}

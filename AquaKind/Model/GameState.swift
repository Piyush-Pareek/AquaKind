import CoreGraphics
import Foundation
import Observation

/// Everything that gets saved on the iPad. Nothing leaves the device.
struct SaveData: Codable, Equatable {
    enum Onboarding: String, Codable {
        /// Type your name, watch the story (and scoop Bubbles up), build him a
        /// home, then the tank.
        case name, story, build, done
    }

    var onboarding: Onboarding = .name
    var childName = ""
    var startDate = Date.now
    var fish: [Fish] = [.newBubbles()]

    /// Stars: the only currency. Earned by caring for the fish and making
    /// things, spent only on making the aquarium bigger. (Moti and Taare were merged into it.)
    var stars = 0
    var streak = 0
    var goodDays = 0

    var lastFed: Date?
    var lastCleaned: Date?

    /// Water taps counted today for the Play mission.
    var playTaps = 0
    var playDay: Date?
    var playRewardPaid = false

    /// Plants the child made, growing in the tank (one of each kind).
    var plants: [Plant] = []

    /// Today's missions, meals and cleaning (a fresh one each morning).
    var today: DayLog?
    var bestStreak = 0
    /// Ready-made decorations (the starter rock, and older saves' shop buys).
    var decor: [Decor] = []
    /// Decor outlines the child coloured, and plants or decorations they drew
    /// freehand, in Aqua Art.
    var art: [TankArt] = []
    /// The aquarium story, added to by itself.
    var scrapbook: [ScrapEntry] = []
    var badges: Set<Badge> = []
    /// When the tank goes to sleep (minutes after midnight). Dinner is open until then.
    var bedtime = GameRules.defaultBedtime

    /// The "double-tap a fish" hint was seen.
    var trickHintSeen = false
    /// The Scrapbook notebook: pages with cut-out stickers.
    var notebook: [NotebookPage] = []
    /// The fish send gentle reminders (meals and bedtime).
    var fishReminders = true
    /// Weekly Tank Day jobs.
    var lastWaterChange: Date?
    var lastAlgaeClean: Date?
    /// What the child picked when building the tank (shape, sand, rock).
    var tankLook = TankLook()
    /// How much each fish trusts the child (0…100), by fish id.
    var trust: [UUID: Int] = [:]
    /// The first look at the tank (lights down, the guide points at Aqua Art) is done.
    var homeIntroDone = false
    /// After colouring: the "Bubbles is hungry, tap Aqua Care" step is done.
    var feedIntroDone = false
    /// The guided tour of the home screen (after the first meal) is done.
    var tourDone = false
    /// The profile picture: "guide:<character>" or "photo:<file>" (nil = first letter).
    var avatar: String?
    /// Theme aquariums. The aquarium on Home lives in fish, plants, decor,
    /// art and tankLook above; the others wait here (My Tank too, while a
    /// theme aquarium is on Home).
    var tanks: [TankSave] = []
    /// Which aquarium is on Home (TankSave.homeID = My Tank).
    var activeTank = TankSave.homeID
    /// Theme stories the child has played (theme ids).
    var themeStoriesPlayed: Set<String> = []
    /// When the child last looked at the Themes screen (for the little dot).
    var themesSeenAt: Date?
    /// Discover & Build: the things the child has made, as "aquarium id/thing id".
    var discoveriesMade: Set<String> = []
    /// Themes are open (My Tank reached its goal once, or the Dev panel opened them).
    var themesOpened = false
}

/// One aquarium: My Tank, or a theme's fresh aquarium ("diwali-2026").
struct TankSave: Codable, Equatable, Identifiable {
    static let homeID = "home"

    var id: String
    var themeID: String?
    var year: Int?
    var fish: [Fish] = []
    var plants: [Plant] = []
    var decor: [Decor] = []
    var art: [TankArt] = []
    var look = TankLook()
    var createdAt = Date.now

    var isHome: Bool { id == Self.homeID }
    var theme: ThemeDay? { ThemeDay.find(themeID) }
    var emoji: String { theme?.emoji ?? "🏠" }
    var title: String {
        guard let theme else { return "My Tank" }
        return year.map { "\(theme.name) \(String($0))" } ?? theme.name
    }
    /// Anything made in it yet?
    var isEmpty: Bool { fish.isEmpty && plants.isEmpty && decor.isEmpty && art.isEmpty }
}

extension SaveData {
    /// Reads a save, using the default for any field an older save doesn't have,
    /// so adding a new field never wipes a child's progress.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SaveData()
        onboarding = (try? c.decodeIfPresent(Onboarding.self, forKey: .onboarding)) ?? d.onboarding
        childName = (try? c.decodeIfPresent(String.self, forKey: .childName)) ?? d.childName
        startDate = (try? c.decodeIfPresent(Date.self, forKey: .startDate)) ?? d.startDate
        fish = (try? c.decodeIfPresent([Fish].self, forKey: .fish)) ?? d.fish
        if let saved = try? c.decodeIfPresent(Int.self, forKey: .stars) {
            stars = saved
        } else {
            // An older save had Moti and Taare: they become stars.
            let old = try decoder.container(keyedBy: OldKeys.self)
            let moti = (try? old.decodeIfPresent(Int.self, forKey: .moti)) ?? 0
            let taare = (try? old.decodeIfPresent(Int.self, forKey: .taare)) ?? 0
            stars = moti + taare
        }
        streak = (try? c.decodeIfPresent(Int.self, forKey: .streak)) ?? d.streak
        goodDays = (try? c.decodeIfPresent(Int.self, forKey: .goodDays)) ?? d.goodDays
        lastFed = (try? c.decodeIfPresent(Date.self, forKey: .lastFed))
        lastCleaned = (try? c.decodeIfPresent(Date.self, forKey: .lastCleaned))
        playTaps = (try? c.decodeIfPresent(Int.self, forKey: .playTaps)) ?? d.playTaps
        playDay = (try? c.decodeIfPresent(Date.self, forKey: .playDay))
        playRewardPaid = (try? c.decodeIfPresent(Bool.self, forKey: .playRewardPaid)) ?? d.playRewardPaid
        plants = (try? c.decodeIfPresent([Plant].self, forKey: .plants)) ?? d.plants
        today = (try? c.decodeIfPresent(DayLog.self, forKey: .today))
        bestStreak = (try? c.decodeIfPresent(Int.self, forKey: .bestStreak)) ?? d.bestStreak
        decor = (try? c.decodeIfPresent([Decor].self, forKey: .decor)) ?? d.decor
        art = (try? c.decodeIfPresent([TankArt].self, forKey: .art)) ?? d.art
        scrapbook = (try? c.decodeIfPresent([ScrapEntry].self, forKey: .scrapbook)) ?? d.scrapbook
        badges = (try? c.decodeIfPresent(Set<Badge>.self, forKey: .badges)) ?? d.badges
        bedtime = (try? c.decodeIfPresent(Int.self, forKey: .bedtime)) ?? d.bedtime
        trickHintSeen = (try? c.decodeIfPresent(Bool.self, forKey: .trickHintSeen)) ?? d.trickHintSeen
        notebook = (try? c.decodeIfPresent([NotebookPage].self, forKey: .notebook)) ?? d.notebook
        fishReminders = (try? c.decodeIfPresent(Bool.self, forKey: .fishReminders)) ?? d.fishReminders
        lastWaterChange = (try? c.decodeIfPresent(Date.self, forKey: .lastWaterChange))
        lastAlgaeClean = (try? c.decodeIfPresent(Date.self, forKey: .lastAlgaeClean))
        tankLook = (try? c.decodeIfPresent(TankLook.self, forKey: .tankLook)) ?? d.tankLook
        trust = (try? c.decodeIfPresent([UUID: Int].self, forKey: .trust)) ?? d.trust
        // Older saves already know the tank, so they skip the first-look intro.
        homeIntroDone = (try? c.decodeIfPresent(Bool.self, forKey: .homeIntroDone)) ?? true
        feedIntroDone = (try? c.decodeIfPresent(Bool.self, forKey: .feedIntroDone)) ?? true
        tourDone = (try? c.decodeIfPresent(Bool.self, forKey: .tourDone)) ?? true
        avatar = try? c.decodeIfPresent(String.self, forKey: .avatar)
        tanks = (try? c.decodeIfPresent([TankSave].self, forKey: .tanks)) ?? d.tanks
        activeTank = (try? c.decodeIfPresent(String.self, forKey: .activeTank)) ?? d.activeTank
        themeStoriesPlayed = (try? c.decodeIfPresent(Set<String>.self, forKey: .themeStoriesPlayed)) ?? d.themeStoriesPlayed
        themesSeenAt = try? c.decodeIfPresent(Date.self, forKey: .themesSeenAt)
        discoveriesMade = (try? c.decodeIfPresent(Set<String>.self, forKey: .discoveriesMade)) ?? d.discoveriesMade
        themesOpened = (try? c.decodeIfPresent(Bool.self, forKey: .themesOpened)) ?? d.themesOpened
    }

    /// Keys only older saves have.
    private enum OldKeys: String, CodingKey { case moti, taare }
}

/// The single source of truth the screens read and change.
/// Screens call methods here; each method updates `data` and saves it.
@Observable
final class GameState {
    private(set) var data: SaveData
    private let store: SaveStore
    /// Testing: every meal is open whatever the time (launch argument "-mealsAnyTime").
    var mealsAnyTime = false

    /// Dev panel: show the tank as day or night whatever the clock says.
    enum DevClock { case auto, day, night }
    var devClock: DevClock = .auto
    /// Dev panel: move the Themes screen's date by this many days (to demo any theme).
    var themeDayShift = 0
    /// The plant or decoration just made in Aqua Art (Home lets the child place it).
    private(set) var lastMadeArt: TankArt.ID?
    /// Shakes given so far in a snack (hungry outside a meal). Not saved: a
    /// snack is over in a moment.
    private(set) var snackGiven = 0

    /// Night time: after bedtime or before 6 AM. The tank dims and the fish sleep.
    func isNight(now: Date = .now) -> Bool {
        switch devClock {
        case .day: return false
        case .night: return true
        case .auto:
            let minute = minuteOfDay(now)
            return !mealsAnyTime && (minute >= data.bedtime || minute < 6 * 60)
        }
    }
    /// Good Days and home jobs waiting to be celebrated on the home screen.
    private(set) var celebrations: [Celebration] = []

    init(store: SaveStore = .onDisk) {
        self.store = store
        self.data = store.load() ?? SaveData()
        // A new fish left unfinished (the app closed mid-painting) doesn't stay.
        data.fish.removeAll { $0.kind != .bubbles && $0.isBlank }
    }

    // MARK: Reading

    var childName: String { data.childName }
    var bubbles: Fish? { data.fish.first { $0.kind == .bubbles } }

    /// Is there room for one more fish in the tank? (Make it bigger with stars in Profile.)
    var canAddFish: Bool { spaceUsed < spaceTotal }
    func dayNumber(now: Date = .now) -> Int {
        GameRules.dayNumber(start: data.startDate, now: now)
    }

    func foodLevel(now: Date = .now) -> Double {
        // Theme aquariums are for making and enjoying: nobody gets hungry there.
        if inThemeTank { return 1 }
        return GameRules.foodLevel(lastFed: data.lastFed, now: now)
    }

    func cleanLevel(now: Date = .now) -> Double {
        if inThemeTank { return 1 }
        // Leftover food makes the water dirty until the Net scoops it up.
        let leftovers = Double(today(now: now).leftovers)
        return max(0, GameRules.cleanLevel(lastCleaned: data.lastCleaned, now: now) - 0.15 * leftovers)
    }

    func playTapsToday(now: Date = .now) -> Int {
        isSameDay(data.playDay, now) ? data.playTaps : 0
    }

    /// Hands over the plant or decoration just made (once), for Home to place.
    func takeLastMadeArt() -> TankArt.ID? {
        defer { lastMadeArt = nil }
        return lastMadeArt
    }

    // MARK: Changing

    /// Saves the child's name. Returns false if the name isn't usable.
    @discardableResult
    func setName(_ raw: String, now: Date = .now) -> Bool {
        guard let name = GameRules.cleanedName(raw) else { return false }
        data.childName = name
        data.startDate = now
        data.onboarding = .story
        if data.scrapbook.isEmpty {
            addPage("Day 1: my first bowl", kind: .milestone, now: now)
        }
        save()
        return true
    }

    /// The tank is built: save what the child picked, put the chosen rock in
    /// the tank (free), and go to the home tank.
    func finishBuilding(_ look: TankLook) {
        data.tankLook = look
        // A brand-new tank: clean glass, clean sand, clear water, and the
        // weekly Tank Day a week from now.
        let now = Date.now
        data.lastCleaned = now
        data.lastWaterChange = now
        data.lastAlgaeClean = now
        let done = data.today?.done ?? []
        data.today = freshDay(now: now)
        data.today?.done.formUnion(done)
        // A meal that was already over before the child even started isn't
        // "missed": it's just not on today's list.
        let minute = minuteOfDay(now)
        if minute >= GameRules.breakfastEnd { data.today?.notToday.insert(.breakfast) }
        if minute >= data.bedtime { data.today?.notToday.insert(.dinner) }
        if let rock = look.starterRock?.decor, !data.decor.contains(where: { $0.kind == rock }) {
            data.decor.append(Decor(kind: rock, inTank: spaceUsed + rock.space <= spaceTotal))
        }
        data.onboarding = .done
        save()
    }

    /// "Back" on the first build step: change the name.
    func backToName() {
        data.onboarding = .name
        save()
    }

    /// The opening story is over (Bubbles is in the glass): build his home.
    func finishStory() {
        data.onboarding = .build
        save()
    }

    /// The first look at the tank is done (the child tapped Aqua Art).
    func finishHomeIntro() {
        data.homeIntroDone = true
        save()
    }

    /// The hungry step is done (the child tapped Food).
    func finishFeedIntro() {
        data.feedIntroDone = true
        save()
    }

    /// The home-screen tour is done.
    func finishTour() {
        data.tourDone = true
        save()
    }

    /// The profile picture (see `SaveData.avatar`).
    func setAvatar(_ avatar: String?) {
        data.avatar = avatar
        save()
    }

    /// Counts one tap on the water. Returns the stars earned (0 most of the time).
    @discardableResult
    func registerWaterTap(now: Date = .now) -> Int {
        if !isSameDay(data.playDay, now) {
            data.playDay = now
            data.playTaps = 0
            data.playRewardPaid = false
        }
        data.playTaps += 1
        var earned = 0
        if data.playTaps >= GameRules.playTapsNeeded && !data.playRewardPaid {
            data.playRewardPaid = true
            earned = GameRules.playReward
            data.stars += earned
            // (The reward was just paid above, so the mission adds none.)
            complete(.play, reward: 0, now: now)
        }
        save()
        return earned
    }

    /// Saves what the child painted in Aqua Art. Returns the stars earned:
    /// each fish pays once, the first time it gets its colours.
    @discardableResult
    func paintFish(_ id: Fish.ID, paint: FishPaint, strokes: Data?, outlineDone: Bool = true,
                   ownOutline: Bool = false) -> Int {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return 0 }
        let wasBlank = data.fish[index].isBlank
        data.fish[index].paint = paint
        data.fish[index].strokes = strokes
        data.fish[index].outlineDone = outlineDone
        data.fish[index].ownOutline = ownOutline
        var earned = 0
        if wasBlank && !data.fish[index].isBlank {
            addPage("\(data.fish[index].name), coloured by me", kind: .fish(id))
            earned = GameRules.makeReward
            data.stars += earned
        }
        save()
        return earned
    }

    /// Plants a plant in the tank. A new plant of the same kind replaces the
    /// old one, so the tank never gets crowded. A new kind of plant pays stars.
    @discardableResult
    func plant(_ kind: PlantKind, paint: PlantPaint) -> Int {
        let firstOfKind = !data.plants.contains { $0.kind == kind }
        data.plants.removeAll { $0.kind == kind }
        data.plants.append(Plant(kind: kind, paint: paint))
        var earned = 0
        if firstOfKind {
            addPage("My \(kind.title.lowercased()), made by me", kind: .milestone)
            earned = GameRules.makeReward
            data.stars += earned
        }
        save()
        return earned
    }
    /// What a fish is like (picked when the child finishes making it).
    func setPersonality(_ id: Fish.ID, _ personality: Personality) {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return }
        data.fish[index].personality = personality
        save()
    }

    /// Saves a fish the child drew freehand: its cut-out picture and drawing.
    /// Returns the stars earned (each new fish pays once).
    @discardableResult
    func drawFish(_ id: Fish.ID, art: Data, drawing: Data?) -> Int {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return 0 }
        let wasBlank = data.fish[index].isBlank
        data.fish[index].art = art
        data.fish[index].drawing = drawing
        var earned = 0
        if wasBlank {
            addPage("\(data.fish[index].name), drawn by me", kind: .fish(id))
            earned = GameRules.makeReward
            data.stars += earned
        }
        save()
        return earned
    }

    /// Saves a decor outline, or a freehand plant or decoration, from Aqua Art.
    /// New things go in the tank (the hub only offers them while there's room);
    /// a thing being made again keeps its place. Returns the stars earned:
    /// every new thing pays (changing an old one pays nothing).
    @discardableResult
    func saveArt(_ item: TankArt) -> Int {
        if let i = data.art.firstIndex(where: { $0.id == item.id }) {
            data.art[i] = item
            save()
            return 0
        }
        var item = item
        item.inTank = spaceUsed + 1 <= spaceTotal
        data.art.append(item)
        lastMadeArt = item.inTank ? item.id : nil
        addPage("\(item.title), made by me", kind: .art(item.id))
        let earned = GameRules.makeReward
        data.stars += earned
        if item.category == .decor { earnBadge(.decorator, now: .now) }
        save()
        return earned
    }

    /// A free place along a row for something new: the spot furthest from
    /// everything already standing in that row.
    func freeSpot(in row: TankRow) -> Double {
        var taken: [CGFloat] = data.art.filter { $0.inTank && $0.row == row }.map { CGFloat($0.x) }
        for plant in data.plants where plant.isInTank {
            let spot = PlantsLayer.spot(for: plant.kind)
            if abs(spot.y - row.baseY) < 40 { taken.append(spot.x) }
        }
        for item in data.decor where item.inTank {
            let spot = item.kind.spot
            if abs(spot.y - row.baseY) < 40 { taken.append(spot.x) }
        }
        let candidates = stride(from: CGFloat(140), through: 1060, by: 40)
        let best = candidates.max { a, b in
            (taken.map { abs($0 - a) }.min() ?? 999) < (taken.map { abs($0 - b) }.min() ?? 999)
        }
        return Double(best ?? 600)
    }

    /// Puts something made in Aqua Art in the tank or away. False if there's no room.
    @discardableResult
    func setInTank(art id: TankArt.ID, _ inTank: Bool) -> Bool {
        guard let i = data.art.firstIndex(where: { $0.id == id }) else { return false }
        if inTank && !data.art[i].inTank && spaceUsed + 1 > spaceTotal { return false }
        data.art[i].inTank = inTank
        save()
        return true
    }

    /// Is there room in the tank for one more thing?
    var hasRoom: Bool { spaceUsed < spaceTotal }

    /// A new fish the child made joins the tank (if there's room).
    @discardableResult
    func addFish(_ fish: Fish) -> Bool {
        guard canAddFish else { return false }
        data.fish.append(fish)
        save()
        return true
    }

    /// Takes a fish out of the tank (a new fish the child didn't finish).
    /// Bubbles always stays.
    func removeFish(_ id: Fish.ID) {
        data.fish.removeAll { $0.id == id && $0.kind != .bubbles }
        save()
    }

    // MARK: Deleting and moving things in the tank

    func deletePlant(_ id: Plant.ID) {
        data.plants.removeAll { $0.id == id }
        save()
    }

    func deleteDecor(_ id: Decor.ID) {
        data.decor.removeAll { $0.id == id }
        save()
    }

    func deleteArt(_ id: TankArt.ID) {
        data.art.removeAll { $0.id == id }
        save()
    }

    /// Puts something where the child dragged it (design space), at this size.
    func move(_ item: TankItemID, to point: CGPoint, scale: Double) {
        let place = ItemPlace(x: Double(point.x), y: Double(point.y), scale: min(2.5, max(0.4, scale)))
        switch item {
        case .plant(let id):
            if let i = data.plants.firstIndex(where: { $0.id == id }) { data.plants[i].place = place }
        case .decor(let id):
            if let i = data.decor.firstIndex(where: { $0.id == id }) { data.decor[i].place = place }
        case .art(let id):
            if let i = data.art.firstIndex(where: { $0.id == id }) { data.art[i].place = place }
        }
        save()
    }

    #if DEBUG
    /// Two ready-made friends for testing the tank (launch argument "-demoFish").
    func addDemoFish() {
        guard data.fish.count == 1 else { return }
        var sunny = Fish(name: "Sunny", kind: .round, paint: FishPaint(colors: [
            .body: 0xFFC93C, .tail: 0xFF8A4C, .fins: 0xFF8A4C, .sideFin: 0xFF5C8A, .stripe: 0xFF5C8A,
        ]))
        sunny.personality = .playful
        sunny.outlineDone = true
        var neela = Fish(name: "Neela", kind: .round, paint: FishPaint(colors: [
            .body: 0x5B8DEF, .tail: 0x4FC3D9, .fins: 0x4FC3D9, .sideFin: 0x7FE0C4, .stripe: 0xFFFFFF,
        ]))
        neela.personality = .shy
        neela.outlineDone = true
        data.fish += [sunny, neela]
        save()
    }
    #endif

    /// The paint-bucket colours of a drawn fish (kept so it can be edited later).
    func setFills(_ id: Fish.ID, _ fills: Data?) {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return }
        data.fish[index].fills = fills
        save()
    }

    /// How big a drawn fish swims (0.5…2).
    func setFishSize(_ id: Fish.ID, _ size: Double) {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return }
        data.fish[index].size = min(2, max(0.5, size))
        save()
    }

    /// The real eyes and mouth on a fish the child drew (nil takes them off).
    func setFace(_ id: Fish.ID, _ face: FishFace?) {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return }
        data.fish[index].face = face.flatMap { $0.isEmpty ? nil : $0 }
        save()
    }

    /// Gives a fish a new name. Returns false (and changes nothing) if the
    /// name isn't usable.
    @discardableResult
    func renameFish(_ id: Fish.ID, to raw: String) -> Bool {
        guard let name = GameRules.cleanedName(raw),
              let index = data.fish.firstIndex(where: { $0.id == id }) else { return false }
        data.fish[index].name = name
        save()
        return true
    }

    /// Dev panel: 4 ready-painted friends swim in straight away (any time,
    /// any tank size), for testing and recording. Names already used are skipped.
    func devAddFourFish() {
        let friends: [(String, Personality, [FishPaint.Part: UInt32])] = [
            ("Sunny", .playful, [.body: 0xFFC93C, .tail: 0xFF8A4C, .fins: 0xFF8A4C, .sideFin: 0xFF5C8A, .stripe: 0xFF5C8A]),
            ("Neela", .shy, [.body: 0x5B8DEF, .tail: 0x4FC3D9, .fins: 0x4FC3D9, .sideFin: 0x7FE0C4, .stripe: 0xFFFFFF]),
            ("Chiku", .bossy, [.body: 0x5CC46B, .tail: 0xFFE27A, .fins: 0xFFE27A, .sideFin: 0x2E7D4A, .stripe: 0xFFFDF8]),
            ("Pari", .sleepy, [.body: 0xFF8FB8, .tail: 0x8E7CF0, .fins: 0x8E7CF0, .sideFin: 0xFFE27A, .stripe: 0xF56FA1]),
        ]
        for (name, personality, colours) in friends where !data.fish.contains(where: { $0.name == name }) {
            var fish = Fish(name: name, kind: .round, paint: FishPaint(colors: colours))
            fish.personality = personality
            fish.outlineDone = true
            data.fish.append(fish)
        }
        save()
    }

    /// Dev panel: take out every fish except Bubbles.
    func devRemoveExtraFish() {
        data.fish.removeAll { $0.kind != .bubbles }
        save()
    }

    /// Dev panel: see the onboarding again (name, build the tank). The game
    /// itself is kept: Bubbles, plants, Good Days…
    func devReplayOnboarding() {
        Self.resetTips()
        data.onboarding = .name
        data.homeIntroDone = false
        data.feedIntroDone = false
        data.tourDone = false
        save()
    }

    /// Dev panel: watch the opening story again (then build the tank, then the
    /// first look at the tank). The game itself is kept.
    func devReplayIntroStory() {
        data.onboarding = .story
        data.homeIntroDone = false
        save()
    }

    /// Starts over. Used by the "-resetGame" launch argument while developing.
    func reset() {
        Self.resetTips()
        data = SaveData()
        celebrations = []
        save()
    }

    // MARK: Private

    private func save() {
        store.save(data)
    }

    /// Every first-time tip (feature tours, the Aqua Art guide) shows again.
    static func resetTips() {
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("featureIntro.") {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private func isSameDay(_ a: Date?, _ b: Date) -> Bool {
        guard let a else { return false }
        return Calendar.current.isDate(a, inSameDayAs: b)
    }
}

// MARK: - The daily routine, Good Days, Inventory, Scrapbook
// (In this file because only GameState itself may change `data`.)

extension GameState {
    // MARK: Today

    /// Today's log (a fresh one if the last one was from another day).
    func today(now: Date = .now) -> DayLog {
        if let log = data.today, Calendar.current.isDate(log.day, inSameDayAs: now) { return log }
        return freshDay(now: now)
    }

    /// Call when the app opens or comes back: starts a new day if needed.
    func startDay(now: Date = .now) {
        ensureToday(now: now)
        save()
    }

    func isDone(_ mission: Mission, now: Date = .now) -> Bool {
        today(now: now).done.contains(mission)
    }

    /// Today's missions (cleaning jobs only when there's something to clean).
    func todayMissions(now: Date = .now) -> [Mission] { today(now: now).missions }

    /// Nothing left to clean for this job today: done, or nothing was dirty.
    func isClean(_ mission: Mission, now: Date = .now) -> Bool {
        let log = today(now: now)
        return log.done.contains(mission) || log.notToday.contains(mission)
    }

    /// Missions still to do today.
    func missionsLeft(now: Date = .now) -> [Mission] {
        today(now: now).missions.filter { !isDone($0, now: now) }
    }

    func markWelcomed(now: Date = .now) {
        ensureToday(now: now)
        data.today?.welcomed = true
        save()
    }

    // MARK: Meals

    private func minuteOfDay(_ now: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// The meal that's open right now (nil between meals and at night).
    func currentMeal(now: Date = .now) -> Meal? {
        if mealsAnyTime {
            return isDone(.breakfast, now: now) ? .dinner : .breakfast
        }
        return GameRules.meal(atMinute: minuteOfDay(now), bedtime: data.bedtime)
    }

    /// "until 12 PM" / "until 9:30 PM".
    func mealCloses(_ meal: Meal) -> String {
        "until " + GameRules.clockText(meal == .breakfast ? GameRules.breakfastEnd : data.bedtime)
    }

    /// When the next meal opens, for "Next meal at 4 PM".
    func nextMealText(now: Date = .now) -> String {
        let minute = minuteOfDay(now)
        if minute < GameRules.breakfastStart { return "Breakfast at \(GameRules.clockText(GameRules.breakfastStart))" }
        if minute < GameRules.dinnerStart { return "Dinner at \(GameRules.clockText(GameRules.dinnerStart))" }
        return "Breakfast tomorrow at \(GameRules.clockText(GameRules.breakfastStart))"
    }

    func shakes(for meal: Meal, now: Date = .now) -> Int {
        today(now: now).shakes[meal] ?? 0
    }

    enum ShakeResult: Equatable {
        /// One more fish ate (its index).
        case fed(Int)
        /// Everyone ate: the meal is done (stars earned).
        case allFed(Int)
        /// Too much food: leftovers.
        case overfed
        /// No meal is open, and nobody is hungry.
        case closed
        /// A snack is done: everyone ate (no stars, it isn't a meal).
        case snackDone
    }

    /// Below this the fish look hungry (Home shows it), so the jar must open.
    static let hungryLevel = 0.3

    /// What the jar is for right now.
    enum FeedWindow: Equatable {
        /// A meal is open (the mission and stars).
        case meal(Meal)
        /// Not a meal, but the fish are hungry (a long gap before dinner, a
        /// missed meal…): a snack, so a hungry fish can always be fed.
        case snack
        /// Nobody is hungry and no meal is open.
        case closed
    }

    /// Hungry, as Home shows it (theme aquariums never are).
    func isHungry(now: Date = .now) -> Bool {
        !inThemeTank && foodLevel(now: now) < Self.hungryLevel
    }

    func feedWindow(now: Date = .now) -> FeedWindow {
        let hungry = isHungry(now: now)
        if let meal = currentMeal(now: now) {
            let mealDone = shakes(for: meal, now: now) >= max(1, fishInTank.count)
            // Fed already this meal but hungry again: a snack. Fed and full:
            // still the meal, so more shakes are too much food (leftovers).
            return mealDone && hungry ? .snack : .meal(meal)
        }
        return hungry ? .snack : .closed
    }

    /// One shake of the food jar: one pinch for one fish.
    @discardableResult
    func shake(now: Date = .now) -> ShakeResult {
        ensureToday(now: now)
        let window = feedWindow(now: now)
        if window == .snack { return snack(now: now) }
        snackGiven = 0
        guard case .meal(let meal) = window else { return .closed }
        let count = max(1, fishInTank.count)
        let given = data.today?.shakes[meal] ?? 0
        if given >= count {
            data.today?.leftovers += 1
            save()
            return .overfed
        }
        data.today?.shakes[meal] = given + 1
        guard given + 1 == count else {
            save()
            return .fed(given)
        }
        data.lastFed = now
        earnBadge(.firstMeal, now: now)
        raiseTrust(by: 2)
        let earned = complete(meal.mission, reward: GameRules.mealReward, now: now)
        save()
        return .allFed(earned)
    }

    /// One shake of a snack: one pinch for one fish; when everyone has had
    /// one, they're full again. No mission and no stars (meals are the routine).
    private func snack(now: Date) -> ShakeResult {
        let count = max(1, fishInTank.count)
        snackGiven += 1
        guard snackGiven >= count else { return .fed(snackGiven - 1) }
        snackGiven = 0
        data.lastFed = now
        raiseTrust(by: 1)
        save()
        return .snackDone
    }

    // MARK: Cleaning

    /// All the smudges are wiped off the glass. Returns the stars earned.
    @discardableResult
    func finishGlass(now: Date = .now) -> Int {
        ensureToday(now: now)
        data.lastCleaned = now
        earnBadge(.sparklyGlass, now: now)
        raiseTrust(by: 1)
        let earned = complete(.wipeGlass, reward: GameRules.cleanReward, now: now)
        save()
        return earned
    }

    /// All the waste is siphoned off the sand. Returns the stars earned.
    @discardableResult
    func finishSand(now: Date = .now) -> Int {
        ensureToday(now: now)
        earnBadge(.cleanSand, now: now)
        raiseTrust(by: 1)
        let earned = complete(.cleanSand, reward: GameRules.cleanReward, now: now)
        save()
        return earned
    }

    /// The Net scoops up one bit of leftover food.
    func scoopLeftover(now: Date = .now) {
        ensureToday(now: now)
        guard let left = data.today?.leftovers, left > 0 else { return }
        data.today?.leftovers = left - 1
        save()
    }

    // MARK: Celebrations

    func dismissCelebration() {
        if !celebrations.isEmpty { celebrations.removeFirst() }
    }

    func owns(_ kind: DecorKind) -> Bool { data.decor.contains { $0.kind == kind } }

    // MARK: Inventory and space

    /// How many things fit: grows each time the aquarium is made bigger.
    var spaceTotal: Int { data.tankLook.capacity }

    /// Fish take 1 space each, plants and decorations their own size.
    var spaceUsed: Int {
        fishInTank.count
            + data.plants.filter(\.isInTank).map(\.kind.space).reduce(0, +)
            + data.decor.filter(\.inTank).map(\.kind.space).reduce(0, +)
            + data.art.filter(\.inTank).count
    }

    /// Puts a decoration in the tank or away. False if there's no room.
    @discardableResult
    func setInTank(decor id: Decor.ID, _ inTank: Bool) -> Bool {
        guard let i = data.decor.firstIndex(where: { $0.id == id }) else { return false }
        if inTank && !data.decor[i].inTank && spaceUsed + data.decor[i].kind.space > spaceTotal { return false }
        data.decor[i].inTank = inTank
        save()
        return true
    }

    /// Puts a plant in the tank or away. False if there's no room.
    @discardableResult
    func setInTank(plant id: Plant.ID, _ inTank: Bool) -> Bool {
        guard let i = data.plants.firstIndex(where: { $0.id == id }) else { return false }
        if inTank && !data.plants[i].isInTank && spaceUsed + data.plants[i].kind.space > spaceTotal { return false }
        data.plants[i].inTank = inTank
        save()
        return true
    }

    // MARK: Profile

    // MARK: Fish in the tank or in their pot

    /// The fish swimming in the tank (not visiting their little pot).
    var fishInTank: [Fish] { data.fish.filter(\.isInTank) }
    /// Fish in the tank that swim as 3D models (outline fish).
    var modelFishInTank: [Fish] { fishInTank.filter { !$0.isDrawn } }
    /// Fish in the tank the child drew freehand (they swim as their own picture).
    var drawnFishInTank: [Fish] { fishInTank.filter(\.isDrawn) }

    /// Moves a fish to its little round pot, or back. Bubbles always stays.
    @discardableResult
    func setInTank(fish id: Fish.ID, _ inTank: Bool) -> Bool {
        guard let i = data.fish.firstIndex(where: { $0.id == id }) else { return false }
        if !inTank && data.fish[i].kind == .bubbles { return false }
        if inTank && !data.fish[i].isInTank && spaceUsed + 1 > spaceTotal { return false }
        data.fish[i].inTank = inTank
        save()
        return true
    }

    // MARK: Tricks and treats

    enum TreatResult: Equatable {
        /// The fish learned a bit more (new skill), maybe a new trick too.
        case learned(skill: Int, unlocked: Trick?)
        /// Enough treats for today.
        case tooMany
    }

    /// A treat after a trick: the fish gets better at it.
    func giveTreat(to id: Fish.ID, for trick: Trick, now: Date = .now) -> TreatResult {
        ensureToday(now: now)
        guard (data.today?.treats ?? 0) < GameRules.treatsPerDay,
              let i = data.fish.firstIndex(where: { $0.id == id }) else { return .tooMany }
        data.today?.treats += 1
        var tricks = data.fish[i].tricks ?? [:]
        let before = data.fish[i].skill(trick) ?? 0
        let after = min(100, before + GameRules.treatSkill)
        tricks[trick] = after
        let unlocked: Trick? = nil
        if before < 100, after == 100 {
            addPage("\(data.fish[i].name) can do a perfect \(trick.title.lowercased())!", kind: .milestone, now: now)
        }
        data.fish[i].tricks = tricks
        save()
        return .learned(skill: after, unlocked: unlocked)
    }

    // MARK: Dev tools (behind the 2007 passcode, for testing)

    static let devPasscode = "2007"

    func devAddStars(_ n: Int) {
        data.stars = max(0, data.stars + n)
        save()
    }

    // MARK: Trust

    func trust(of id: Fish.ID) -> Int {
        if let value = data.trust[id] { return value }
        return data.fish.first { $0.id == id }.map(GameRules.startTrust) ?? 15
    }

    /// More trust for some fish (all fish in the tank when `ids` is nil).
    func raiseTrust(_ ids: [Fish.ID]? = nil, by amount: Int) {
        for id in ids ?? fishInTank.map(\.id) {
            data.trust[id] = min(100, trust(of: id) + amount)
        }
        save()
    }

    /// All of today's missions done at once (a Good Day, with its rewards).
    func devFinishToday(now: Date = .now) {
        ensureToday(now: now)
        data.lastFed = now
        data.lastCleaned = now
        data.today?.leftovers = 0
        data.playDay = now
        data.playTaps = GameRules.playTapsNeeded
        data.playRewardPaid = true
        for mission in Mission.allCases {
            complete(mission, reward: mission.reward, now: now)
        }
        save()
    }

    /// A fresh day: missions, meals, cleaning and treats start again.
    func devNewDay(now: Date = .now) {
        data.today = freshDay(now: now)
        data.playTaps = 0
        data.playRewardPaid = false
        save()
    }

    /// Fed and clean right now (happy rings, no leftovers).
    func devFillNeeds(now: Date = .now) {
        ensureToday(now: now)
        data.lastFed = now
        data.lastCleaned = now
        data.today?.leftovers = 0
        save()
    }

    func markTrickHintSeen() {
        guard !data.trickHintSeen else { return }
        data.trickHintSeen = true
        save()
    }

    // MARK: Weekly Tank Day

    var waterChangeDue: Bool { GameRules.weeklyDue(last: data.lastWaterChange, now: .now) }
    var algaeDue: Bool { GameRules.weeklyDue(last: data.lastAlgaeClean, now: .now) }

    /// Fresh water: a quarter of the water changed. Returns the stars earned.
    @discardableResult
    func finishWaterChange(now: Date = .now) -> Int {
        let fresh = GameRules.weeklyDue(last: data.lastWaterChange, now: now)
        data.lastWaterChange = now
        data.lastCleaned = now
        guard fresh else { save(); return 0 }
        data.stars += GameRules.tankDayReward
        addPage("Tank Day: fresh water for everyone!", kind: .milestone, now: now)
        save()
        return GameRules.tankDayReward
    }

    /// The algae is scraped off. Returns the stars earned.
    @discardableResult
    func finishAlgae(now: Date = .now) -> Int {
        let fresh = GameRules.weeklyDue(last: data.lastAlgaeClean, now: now)
        data.lastAlgaeClean = now
        guard fresh else { save(); return 0 }
        data.stars += GameRules.tankDayReward
        addPage("Tank Day: no more algae!", kind: .milestone, now: now)
        save()
        return GameRules.tankDayReward
    }

    // MARK: Notebook (stickers the child cuts out and sticks in)

    /// The pages (there is always at least one).
    var notebookPages: [NotebookPage] { data.notebook.isEmpty ? [NotebookPage()] : data.notebook }

    func addNotebookPage() {
        if data.notebook.isEmpty { data.notebook = [NotebookPage()] }
        data.notebook.append(NotebookPage(paper: data.notebook.count % NotebookPaper.colours.count))
        save()
    }

    func paste(_ sticker: PlacedSticker, onPage index: Int) {
        if data.notebook.isEmpty { data.notebook = [NotebookPage()] }
        guard data.notebook.indices.contains(index) else { return }
        data.notebook[index].stickers.append(sticker)
        save()
    }

    func moveSticker(_ id: PlacedSticker.ID, onPage index: Int, x: CGFloat, y: CGFloat, scale: CGFloat, rotation: Double) {
        guard data.notebook.indices.contains(index),
              let i = data.notebook[index].stickers.firstIndex(where: { $0.id == id }) else { return }
        data.notebook[index].stickers[i].x = min(1, max(0, x))
        data.notebook[index].stickers[i].y = min(1, max(0, y))
        data.notebook[index].stickers[i].scale = min(3, max(0.4, scale))
        data.notebook[index].stickers[i].rotation = rotation
        save()
    }

    func peelSticker(_ id: PlacedSticker.ID, onPage index: Int) {
        guard data.notebook.indices.contains(index) else { return }
        data.notebook[index].stickers.removeAll { $0.id == id }
        save()
    }

    /// Hold a sticker to lock it in place; hold again to unlock. Returns the new state.
    @discardableResult
    func toggleStickerLock(_ id: PlacedSticker.ID, onPage index: Int) -> Bool {
        if data.notebook.isEmpty { data.notebook = [NotebookPage()] }
        guard data.notebook.indices.contains(index),
              let i = data.notebook[index].stickers.firstIndex(where: { $0.id == id }) else { return false }
        let locked = !data.notebook[index].stickers[i].isLocked
        data.notebook[index].stickers[i].locked = locked
        save()
        return locked
    }

    /// The page colour (see `NotebookPaper`).
    func setNotebookPaper(_ colour: Int, onPage index: Int) {
        if data.notebook.isEmpty { data.notebook = [NotebookPage()] }
        guard data.notebook.indices.contains(index) else { return }
        data.notebook[index].paper = colour
        save()
    }

    /// The child's handwriting on a page (PencilKit data; nil = nothing written).
    func setNotebookInk(_ ink: Data?, onPage index: Int) {
        if data.notebook.isEmpty { data.notebook = [NotebookPage()] }
        // Unchanged (e.g. just opened for writing): no need to save again.
        guard data.notebook.indices.contains(index), data.notebook[index].ink != ink else { return }
        data.notebook[index].ink = ink
        save()
    }

    /// A new, empty sticky note near the middle of a page, returned so it can
    /// be opened straight away to write on.
    @discardableResult
    func addStickyNote(onPage index: Int) -> StickyNote? {
        if data.notebook.isEmpty { data.notebook = [NotebookPage()] }
        guard data.notebook.indices.contains(index) else { return nil }
        let count = data.notebook[index].stickyNotes.count
        let note = StickyNote(x: .random(in: 0.3...0.7), y: .random(in: 0.3...0.7),
                              rotation: .random(in: -6...6), colour: count % StickyNote.colours.count)
        data.notebook[index].notes = data.notebook[index].stickyNotes + [note]
        save()
        return note
    }

    /// Keeps what the child wrote or typed on a note (and its colour).
    func updateStickyNote(_ note: StickyNote, onPage index: Int) {
        guard data.notebook.indices.contains(index),
              let i = data.notebook[index].stickyNotes.firstIndex(where: { $0.id == note.id }) else { return }
        data.notebook[index].notes?[i] = note
        save()
    }

    func moveStickyNote(_ id: StickyNote.ID, onPage index: Int, x: CGFloat, y: CGFloat) {
        guard data.notebook.indices.contains(index),
              let i = data.notebook[index].stickyNotes.firstIndex(where: { $0.id == id }) else { return }
        data.notebook[index].notes?[i].x = min(1, max(0, x))
        data.notebook[index].notes?[i].y = min(1, max(0, y))
        save()
    }

    func removeStickyNote(_ id: StickyNote.ID, onPage index: Int) {
        guard data.notebook.indices.contains(index) else { return }
        data.notebook[index].notes?.removeAll { $0.id == id }
        save()
    }

    /// The child's own things to cut out: their photos, their fish, the badges
    /// they earned (emoji stickers are in `StickerCatalog`).
    var stickerSheet: [StickerSource] {
        var all: [StickerSource] = []
        for entry in data.scrapbook.reversed() {
            if case .photo(let file) = entry.kind { all.append(.photo(file)) }
        }
        all += data.fish.map { .fish($0.id) }
        all += Badge.allCases.filter { data.badges.contains($0) }.map { .badge($0) }
        return all
    }

    // MARK: Fish reminders

    func setFishReminders(_ on: Bool) {
        data.fishReminders = on
        save()
    }

    // MARK: Photos (stay on this iPad)

    static var photosFolder: URL { URL.applicationSupportDirectory.appending(path: "Photos") }

    /// Saves a photo into the Scrapbook.
    func addPhoto(_ jpeg: Data, title: String, now: Date = .now) {
        let name = UUID().uuidString + ".jpg"
        do {
            try FileManager.default.createDirectory(at: Self.photosFolder, withIntermediateDirectories: true)
            try jpeg.write(to: Self.photosFolder.appending(path: name), options: .atomic)
        } catch {
            print("AquaKind: could not save photo – \(error)")
            return
        }
        addPage(title, kind: .photo(name), now: now)
        save()
    }

    // MARK: Private

    /// A new day's dirt follows what really happened (docs: Aqua Care sync):
    /// - the day the tank is built, it's brand new: no smudges, no dirt;
    /// - fingerprints on the glass come from yesterday's taps on the tank;
    /// - dirt on the sand comes from yesterday's meals (fish poop), more fish, more dirt;
    /// - away for a few days: it has built up a bit.
    /// A job with nothing to clean is left off today's list (so a Good Day is still possible).
    private func freshDay(now: Date, previous: DayLog? = nil) -> DayLog {
        let cal = Calendar.current
        let day = cal.startOfDay(for: now)
        var log = DayLog(day: day, smudges: 0, waste: 0)
        let builtToday = cal.isDate(data.startDate, inSameDayAs: now)
        if !builtToday {
            let fish = max(1, fishInTank.count)
            if let previous, let gap = cal.dateComponents([.day], from: previous.day, to: day).day, gap == 1 {
                let meals = [Mission.breakfast, .dinner].filter(previous.done.contains).count
                let taps = isSameDay(data.playDay, previous.day) ? data.playTaps : 0
                log.waste = min(6, meals * fish)
                log.smudges = min(5, 1 + taps / 8)
            } else {
                log.waste = min(6, 2 * fish)
                log.smudges = 3
            }
        }
        if log.smudges == 0 { log.notToday.insert(.wipeGlass) }
        if log.waste == 0 { log.notToday.insert(.cleanSand) }
        return log
    }

    /// Starts today's log. A day without a Good Day starts the streak again.
    private func ensureToday(now: Date) {
        let calendar = Calendar.current
        if let log = data.today {
            guard !calendar.isDate(log.day, inSameDayAs: now) else { return }
            let gap = calendar.dateComponents([.day], from: log.day, to: calendar.startOfDay(for: now)).day ?? 1
            let missed = max(0, gap - 1) + (log.goodDay ? 0 : 1)
            if missed > 0 { data.streak = 0 }
        }
        data.today = freshDay(now: now, previous: data.today)
        // The Play mission counts taps per day too.
        if isSameDay(data.playDay, now), data.playRewardPaid {
            data.today?.done.insert(.play)
        }
    }

    /// Marks a mission done (once), pays its stars, and checks for a Good Day.
    @discardableResult
    private func complete(_ mission: Mission, reward: Int, now: Date) -> Int {
        ensureToday(now: now)
        guard data.today?.done.contains(mission) == false else { return 0 }
        data.today?.done.insert(mission)
        data.stars += reward
        checkGoodDay(now: now)
        return reward
    }

    /// All five missions done: a Good Day! Bonus stars and the streak grows.
    private func checkGoodDay(now: Date) {
        guard let log = data.today, !log.goodDay,
              log.missions.allSatisfy(log.done.contains) else { return }
        data.today?.goodDay = true
        data.goodDays += 1
        raiseTrust(by: 4)
        data.streak += 1
        data.bestStreak = max(data.bestStreak, data.streak)
        data.stars += GameRules.goodDayBonus
        earnBadge(.firstGoodDay, now: now)
        if data.streak >= 3 { earnBadge(.threeDays, now: now) }

        // A whole week of Good Days: the Weekly Star badge.
        let star = data.streak % 7 == 0
        if star {
            data.badges.insert(.weekStar)
            addPage("Weekly Star, week \(data.streak / 7)", kind: .badge(.weekStar), now: now)
        }
        celebrations.append(Celebration(kind: .goodDay(streak: data.streak, goodDays: data.goodDays, star: star)))
    }

    private func earnBadge(_ badge: Badge, now: Date) {
        guard !data.badges.contains(badge) else { return }
        data.badges.insert(badge)
        addPage(badge.title, kind: .badge(badge), now: now)
    }

    private func addPage(_ title: String, kind: ScrapEntry.Kind, now: Date = .now) {
        data.scrapbook.append(ScrapEntry(date: now, title: title, kind: kind))
    }
}

/// Reads and writes `SaveData` as JSON in Application Support.
/// Tests use `.inMemory` so they never touch the real save.
struct SaveStore {
    let load: () -> SaveData?
    let save: (SaveData) -> Void

    static var onDisk: SaveStore {
        let url = URL.applicationSupportDirectory.appending(path: "aquakind-save.json")
        return SaveStore(
            load: {
                guard let bytes = try? Data(contentsOf: url) else { return nil }
                return try? JSONDecoder().decode(SaveData.self, from: bytes)
            },
            save: { data in
                do {
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try JSONEncoder().encode(data).write(to: url, options: .atomic)
                } catch {
                    print("AquaKind: could not save – \(error)")
                }
            }
        )
    }

    static func inMemory(_ initial: SaveData? = nil) -> SaveStore {
        final class Box { var value: SaveData? }
        let box = Box()
        box.value = initial
        return SaveStore(load: { box.value }, save: { box.value = $0 })
    }
}

// MARK: - Theme aquariums
// (In this file because only GameState itself may change `data`.)
//
// The aquarium on Home always lives in data.fish, plants, decor, art and
// tankLook, so everything else in the game keeps working unchanged. Switching
// puts the current one away in data.tanks and takes the other one out.

extension GameState {
    /// The day the Themes screen goes by (the Dev panel can move it).
    var themeToday: Date {
        Calendar.current.date(byAdding: .day, value: themeDayShift, to: .now) ?? .now
    }

    /// The 🎉 Themes button shows once the tank is built and Bubbles has his
    /// colours (it doesn't wait for the guide's tour, which only starts after
    /// the first meal).
    var themesUnlocked: Bool {
        // For now: always shown (the user asked, 2026-11-23). The later rule was
        // onboarding done + Bubbles coloured.
        GameRules.themesOn
    }

    /// A theme aquarium is on Home (no feeding, cleaning or missions there).
    var inThemeTank: Bool { data.activeTank != TankSave.homeID }
    /// The theme of the aquarium on Home (nil = My Tank).
    var activeTheme: ThemeDay? { currentTank.theme }

    /// The aquarium on Home, with what's in it right now.
    var currentTank: TankSave {
        var tank = data.tanks.first { $0.id == data.activeTank } ?? Self.newTank(id: data.activeTank)
        tank.fish = data.fish
        tank.plants = data.plants
        tank.decor = data.decor
        tank.art = data.art
        tank.look = data.tankLook
        return tank
    }

    /// Every aquarium: My Tank first, then theme aquariums, newest first.
    var allTanks: [TankSave] {
        var list = data.tanks.filter { $0.id != data.activeTank }
        list.append(currentTank)
        if !list.contains(where: \.isHome) { list.append(Self.newTank(id: TankSave.homeID)) }
        return list.sorted { a, b in
            if a.isHome != b.isHome { return a.isHome }
            return a.createdAt > b.createdAt
        }
    }

    func tankID(_ theme: ThemeDay, year: Int) -> String { "\(theme.id)-\(year)" }

    /// This year's aquarium for the theme, if the child has built it.
    func builtTank(_ theme: ThemeDay) -> TankSave? {
        guard let year = theme.current(on: themeToday)?.year else { return nil }
        let id = tankID(theme, year: year)
        return allTanks.first { $0.id == id }
    }

    /// ✓ in My Aquariums: put this aquarium on Home.
    func switchTank(to id: String) {
        guard id != data.activeTank else { return }
        let target = id == TankSave.homeID
            ? (data.tanks.first { $0.id == id } ?? Self.newTank(id: id))
            : data.tanks.first { $0.id == id }
        guard let target else { return }
        putAwayCurrentTank()
        takeOut(target)
        save()
    }

    /// 🔨 Build: a fresh, empty aquarium for an open theme (or this year's,
    /// if it's already built), put on Home. False if the theme isn't open.
    @discardableResult
    func buildThemeTank(_ theme: ThemeDay, now: Date = .now) -> Bool {
        let today = themeToday
        guard theme.isOpen(on: today), let year = theme.current(on: today)?.year else { return false }
        let id = tankID(theme, year: year)
        if id == data.activeTank { return true }
        if data.tanks.contains(where: { $0.id == id }) {
            switchTank(to: id)
            return true
        }
        // The same glass as My Tank, the theme's own sand, smooth (no hills).
        var look = data.activeTank == TankSave.homeID
            ? data.tankLook
            : (data.tanks.first { $0.isHome }?.look ?? TankLook())
        look.sand = theme.sand
        look.sandShape = nil
        let fresh = TankSave(id: id, themeID: theme.id, year: year, look: look, createdAt: now)
        putAwayCurrentTank()
        data.tanks.append(fresh)
        takeOut(fresh)
        addPage("My \(theme.name) aquarium", kind: .milestone, now: now)
        save()
        return true
    }

    // MARK: Bring things from another aquarium (My things)

    /// Puts a copy of a fish from another aquarium in this one. It's a new
    /// fish with its own id and its own copy of the colours and drawing, so
    /// changing either one later never changes the other. It swims in the
    /// tank if there's room, else waits in its pot. False: nothing copied.
    @discardableResult
    func copyHere(fish original: Fish) -> Bool {
        var fish = original
        fish.id = UUID()
        // Only one real Bubbles (and story family): a copy is just a fish
        // that looks the same (its shape is kept in `shape`).
        if fish.kind != .round { fish.kind = .round }
        // A new fish learns its own tricks.
        fish.tricks = nil
        fish.inTank = spaceUsed + 1 <= spaceTotal
        data.fish.append(fish)
        save()
        return true
    }

    /// Puts a copy of a plant or decoration from another aquarium in this
    /// one: new id, its own copy of the drawing, at a free spot in its row.
    /// In the tank if there's room, else stored.
    @discardableResult
    func copyHere(art original: TankArt) -> Bool {
        var item = original
        item.id = UUID()
        item.place = nil
        item.x = freeSpot(in: item.row)
        item.inTank = spaceUsed + 1 <= spaceTotal
        data.art.append(item)
        save()
        return true
    }

    /// Puts a copy of a plant from another aquarium in this one (new id, its
    /// own colours), at its usual spot. In the tank if there's room, else in its pot.
    @discardableResult
    func copyHere(plant original: Plant) -> Bool {
        var plant = original
        plant.id = UUID()
        plant.place = nil
        plant.inTank = spaceUsed + plant.kind.space <= spaceTotal
        data.plants.append(plant)
        save()
        return true
    }

    /// Puts a copy of a decoration from another aquarium in this one (new id),
    /// at its usual spot. In the tank if there's room, else stored.
    @discardableResult
    func copyHere(decor original: Decor) -> Bool {
        var item = original
        item.id = UUID()
        item.place = nil
        item.inTank = spaceUsed + item.kind.space <= spaceTotal
        data.decor.append(item)
        save()
        return true
    }

    // MARK: A bigger aquarium (Profile)

    /// The aquarium on Home can still grow (stars are checked when buying).
    var canMakeTankBigger: Bool { data.tankLook.nextSizeCost != nil }

    /// Pays the stars and makes the aquarium on Home one size bigger.
    @discardableResult
    func makeTankBigger() -> Bool {
        guard canMakeTankBigger, let cost = data.tankLook.nextSizeCost, data.stars >= cost else { return false }
        data.stars -= cost
        data.tankLook.size = data.tankLook.sizeLevel + 1
        addPage("My aquarium got bigger!", kind: .milestone)
        save()
        return true
    }

    /// Dev panel: jump the aquarium on Home to a size (0…9), for free. An old
    /// tank (from before the length slider) becomes a new-style one first.
    func devSetTankSize(_ level: Int) {
        if data.tankLook.isOldTank { data.tankLook.length = 0.6 }
        data.tankLook.size = min(TankLook.maxSize, max(0, level))
        save()
    }

    // MARK: Themes open after My Tank is built up

    /// What's in My Tank (even while a theme aquarium is on Home).
    var homeTankCounts: (fish: Int, plants: Int, decor: Int) {
        let home = data.activeTank == TankSave.homeID ? currentTank : (data.tanks.first { $0.isHome } ?? currentTank)
        let rock = home.look.starterRock?.decor
        let fish = home.fish.filter(\.isInTank).count
        let plants = home.plants.filter(\.isInTank).count + home.art.filter { $0.inTank && $0.category == .plant }.count
        let decor = home.decor.filter { $0.inTank && $0.kind != rock }.count + home.art.filter { $0.inTank && $0.category == .decor }.count
        return (fish, plants, decor)
    }

    var meetsThemeGoal: Bool {
        let c = homeTankCounts
        return c.fish >= GameRules.themesNeedFish && c.plants >= GameRules.themesNeedPlants && c.decor >= GameRules.themesNeedDecor
    }

    /// Themes can be used (once opened they stay open).
    var themesOpen: Bool { data.themesOpened || meetsThemeGoal }

    /// Opens Themes for good. True the first time (for the celebration).
    @discardableResult
    func openThemes() -> Bool {
        guard !data.themesOpened else { return false }
        data.themesOpened = true
        save()
        return true
    }

    /// Dev panel: lock Themes again (to test the goal).
    func devLockThemes() {
        data.themesOpened = false
        save()
    }

    // MARK: Discover & Build (docs/Theme_Discover.md)

    private func discoveryKey(_ thing: Discovery) -> String { "\(data.activeTank)/\(thing.id)" }

    /// Has the child made their own version of this thing in the aquarium on Home?
    func hasMade(_ thing: Discovery) -> Bool { data.discoveriesMade.contains(discoveryKey(thing)) }

    /// How many of the theme's things are made in the aquarium on Home.
    func madeCount(_ discovery: ThemeDiscovery) -> Int { discovery.things.filter(hasMade).count }

    func markDiscovered(_ thing: Discovery) {
        guard !hasMade(thing) else { return }
        data.discoveriesMade.insert(discoveryKey(thing))
        save()
    }

    func markThemeStoryPlayed(_ id: String) {
        guard !data.themeStoriesPlayed.contains(id) else { return }
        data.themeStoriesPlayed.insert(id)
        save()
    }

    /// The Themes screen was opened: the little dot goes away.
    func markThemesSeen() {
        data.themesSeenAt = themeToday
        save()
    }

    /// The little dot on 🎉 Themes: a theme has opened since the child last looked.
    var hasNewTheme: Bool {
        let today = themeToday
        let open = ThemeDay.openNow(on: today)
        guard let seen = data.themesSeenAt else { return !open.isEmpty }
        return open.contains { ($0.current(on: today)?.opens ?? .distantPast) > seen }
    }

    private static func newTank(id: String) -> TankSave {
        TankSave(id: id, createdAt: id == TankSave.homeID ? .distantPast : .now)
    }

    private func putAwayCurrentTank() {
        let tank = currentTank
        if let i = data.tanks.firstIndex(where: { $0.id == tank.id }) {
            data.tanks[i] = tank
        } else {
            data.tanks.append(tank)
        }
    }

    private func takeOut(_ tank: TankSave) {
        data.fish = tank.fish
        data.plants = tank.plants
        data.decor = tank.decor
        data.art = tank.art
        data.tankLook = tank.look
        data.activeTank = tank.id
    }
}

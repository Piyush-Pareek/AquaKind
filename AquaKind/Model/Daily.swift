import Foundation

// The daily routine: two meals at set times, two cleaning jobs and play.
// Doing all five makes a Good Day: bonus stars and a longer streak. Prototypes: 2-Daily-21-missions, 2-Daily-25-goodday.

/// Fish eat small meals at set times.
enum Meal: String, Codable, CaseIterable {
    case breakfast, dinner

    var title: String {
        switch self {
        case .breakfast: "Breakfast"
        case .dinner: "Dinner"
        }
    }

    var mission: Mission {
        switch self {
        case .breakfast: .breakfast
        case .dinner: .dinner
        }
    }
}

/// One of today's five jobs.
enum Mission: String, Codable, CaseIterable, Identifiable {
    case breakfast, wipeGlass, cleanSand, play, dinner
    var id: String { rawValue }

    var title: String {
        switch self {
        case .breakfast: "Breakfast"
        case .wipeGlass: "Wipe the glass"
        case .cleanSand: "Clean the sand"
        case .play: "Play with Bubbles"
        case .dinner: "Dinner"
        }
    }

    var systemImage: String {
        switch self {
        case .breakfast: "sun.horizon.fill"
        case .wipeGlass: "sparkles"
        case .cleanSand: "circle.dotted"
        case .play: "hand.tap.fill"
        case .dinner: "moon.stars.fill"
        }
    }

    /// stars for doing it.
    var reward: Int {
        switch self {
        case .breakfast, .dinner: GameRules.mealReward
        case .wipeGlass, .cleanSand: GameRules.cleanReward
        case .play: GameRules.playReward
        }
    }
}

/// What happened today. A fresh one starts every morning.
struct DayLog: Codable, Equatable {
    /// The start of the day this log is for.
    var day: Date
    var done: Set<Mission> = []
    /// Missions that aren't on today's list (nothing to clean: a brand-new
    /// tank, or no meals or taps yesterday). They're left out, not ticked.
    var notToday: Set<Mission> = []
    /// Food shakes given at each meal (one per fish; more is overfeeding).
    var shakes: [Meal: Int] = [:]
    /// Food nobody ate. It dirties the water until the Net scoops it up.
    var leftovers = 0
    /// Smudges on the glass and waste dots on the sand this morning.
    var smudges = 4
    var waste = 3
    /// All five missions done (paid once).
    var goodDay = false
    /// The "Good morning!" card was shown.
    var welcomed = false
    /// Treats given after tricks (a few a day is fine; more is bad for fish).
    var treats = 0
}

extension DayLog {
    /// Reads older logs too: anything missing gets its default (so adding a
    /// field never wipes a save).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(Date.self, forKey: .day)
        done = (try? c.decodeIfPresent(Set<Mission>.self, forKey: .done)) ?? []
        notToday = (try? c.decodeIfPresent(Set<Mission>.self, forKey: .notToday)) ?? []
        shakes = (try? c.decodeIfPresent([Meal: Int].self, forKey: .shakes)) ?? [:]
        leftovers = (try? c.decodeIfPresent(Int.self, forKey: .leftovers)) ?? 0
        smudges = (try? c.decodeIfPresent(Int.self, forKey: .smudges)) ?? 4
        waste = (try? c.decodeIfPresent(Int.self, forKey: .waste)) ?? 3
        goodDay = (try? c.decodeIfPresent(Bool.self, forKey: .goodDay)) ?? false
        welcomed = (try? c.decodeIfPresent(Bool.self, forKey: .welcomed)) ?? false
        treats = (try? c.decodeIfPresent(Int.self, forKey: .treats)) ?? 0
    }
}

extension DayLog {
    /// Today's missions, in order (without the ones with nothing to do today).
    var missions: [Mission] { Mission.allCases.filter { !notToday.contains($0) } }
}

/// Tricks a fish can learn. Each has a skill from 0 to 100: a new fish does
/// it slowly and wobbly, a well-trained one does it perfectly.
enum Trick: String, Codable, CaseIterable, Identifiable {
    case roll, spin, jump, flip, dance
    var id: String { rawValue }

    var title: String {
        switch self {
        case .roll: "Roll"
        case .spin: "Spin"
        case .jump: "Jump"
        case .flip: "Flip"
        case .dance: "Dance"
        }
    }

    var systemImage: String {
        switch self {
        case .roll: "arrow.2.circlepath"
        case .spin: "arrow.clockwise"
        case .jump: "arrow.up"
        case .flip: "arrow.uturn.up"
        case .dance: "music.note"
        }
    }

    /// The next trick a fish can start learning once this one is good.
    var next: Trick? {
        let all = Trick.allCases
        guard let i = all.firstIndex(of: self), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
}

/// Something to celebrate on the home screen (one card at a time).
struct Celebration: Identifiable, Equatable {
    enum Kind: Equatable {
        case goodDay(streak: Int, goodDays: Int, star: Bool)
    }

    let id = UUID()
    let kind: Kind
}

/// Badges and stickers the child can collect in the Scrapbook.
enum Badge: String, Codable, CaseIterable, Identifiable {
    case firstMeal, sparklyGlass, cleanSand, firstGoodDay, threeDays, weekStar, decorator
    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstMeal: "First meal"
        case .sparklyGlass: "Sparkly Glass"
        case .cleanSand: "Clean Sand"
        case .firstGoodDay: "First Good Day"
        case .threeDays: "3 days in a row"
        case .weekStar: "Weekly Star"
        case .decorator: "Tank Decorator"
        }
    }

    var systemImage: String {
        switch self {
        case .firstMeal: "fork.knife"
        case .sparklyGlass: "sparkles"
        case .cleanSand: "circle.dotted"
        case .firstGoodDay: "sun.max.fill"
        case .threeDays: "flame.fill"
        case .weekStar: "star.fill"
        case .decorator: "building.columns.fill"
        }
    }

    /// How to get it (shown while it's still locked).
    var howTo: String {
        switch self {
        case .firstMeal: "Feed your fish once"
        case .sparklyGlass: "Wipe the glass clean"
        case .cleanSand: "Siphon the sand"
        case .firstGoodDay: "Do all of today's jobs in Aqua Care"
        case .threeDays: "Good Days 3 days in a row"
        case .weekStar: "Good Days 7 days in a row"
        case .decorator: "Make a decoration"
        }
    }
}

/// One page in the Scrapbook. Added by themselves as the story goes on.
struct ScrapEntry: Codable, Identifiable, Equatable {
    enum Kind: Codable, Equatable {
        case milestone
        case badge(Badge)
        case fish(Fish.ID)
        case sticker
        /// A photo (a selfie with the fish, or a snap of the tank), saved on this iPad.
        case photo(String)
        /// A plant or decoration the child made in Aqua Art.
        case art(TankArt.ID)
    }

    var id = UUID()
    var date: Date
    var title: String
    var kind: Kind

    var systemImage: String {
        switch kind {
        case .milestone: "flag.fill"
        case .badge(let badge): badge.systemImage
        case .fish: "fish.fill"
        case .sticker: "heart.fill"
        case .photo: "camera.fill"
        case .art: "paintbrush.pointed.fill"
        }
    }

    /// Older pages said "My my own plant…": read them the right way.
    var shownTitle: String { title.replacingOccurrences(of: "My my own", with: "My own") }
}

/// Real fish-keeping facts, shown after a job is done.
enum FishFacts {
    static let glass = "Algae grows with light and leftover food."
    static let sand = "More fish make more waste, so big tanks need more cleaning."
    static let net = "Food nobody eats goes bad and makes the water cloudy."
    static let meal = "Fish have tiny tummies. A pinch for each fish is enough!"
    static let closed = "Fish eat small meals at set times."
}

extension GameRules {
    // MARK: Missions and rewards

    static let mealReward = 5
    /// Treats a day before they become too many.
    static let treatsPerDay = 5
    /// Skill gained from each treat after a trick.
    static let treatSkill = 12
    static let cleanReward = 10
    static let goodDayBonus = 10

    /// Meals: breakfast from 5 AM to noon, dinner from 4 PM to bedtime.
    static let breakfastStart = 5 * 60
    static let breakfastEnd = 12 * 60
    static let dinnerStart = 16 * 60
    static let defaultBedtime = 21 * 60 + 30

    /// Which meal is open at a time of day (minutes after midnight).
    static func meal(atMinute minute: Int, bedtime: Int) -> Meal? {
        if minute >= breakfastStart && minute < breakfastEnd { return .breakfast }
        if minute >= dinnerStart && minute < bedtime { return .dinner }
        return nil
    }

    /// "4 PM", "9:30 PM".
    static func clockText(_ minute: Int) -> String {
        let h = minute / 60, m = minute % 60
        let hour12 = h % 12 == 0 ? 12 : h % 12
        let suffix = h < 12 ? "AM" : "PM"
        return m == 0 ? "\(hour12) \(suffix)" : "\(hour12):\(String(format: "%02d", m)) \(suffix)"
    }

    /// The glass gets smudgy and the sand dirty every day; more fish, more waste.
    static func waste(fishCount: Int) -> Int { min(6, 2 + fishCount) }
}

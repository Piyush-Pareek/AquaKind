import SwiftUI

/// One theme on the Themes screen: a festival, a national day, a state day,
/// a world day or a season. Each one opens its own fresh aquarium.
/// (The whole idea, with the reasons: docs/Festival_Tanks_Concept.md.)
///
/// Rules:
/// - A theme can be **built** from 7 days before its first day until 14 days
///   after its last day. Seasons are open for the whole season.
/// - Its story can be **played** from the moment it shows in "Coming up"
///   (60 days before it opens).
/// - Nothing is ever pushed: themes only show on the Themes screen.
struct ThemeDay: Identifiable, Equatable {
    /// For planning and balance only. Never shown to the child (no religion labels).
    enum Kind: String { case festival, national, state, world, season }

    struct Day: Equatable {
        let y: Int, m: Int, d: Int
        var date: Date { Calendar.current.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast }
    }

    /// When it happens.
    enum When: Equatable {
        /// The same date every year (Republic Day, Christmas…), from one day to another.
        case fixed(m: Int, d: Int, toM: Int, toD: Int)
        /// Dates that move every year (lunar festivals): first and last day, by year.
        /// **Check every year against the official holiday list.**
        case table([Int: [Day]])
        /// A season: open for the whole stretch (it may run into the next year).
        case season(m: Int, d: Int, toM: Int, toD: Int)
    }

    /// One scene of the story: big pictures (emoji art) and one or two sentences.
    struct Scene: Equatable {
        let art: [String]
        let text: String
    }

    let id: String
    let name: String
    let emoji: String
    let kind: Kind
    /// One line under the name on the invitation card.
    let line: String
    /// The theme's own greeting, on the invitation card.
    let greeting: String
    let when: When
    /// The theme's colours: the drawing page's colour pill.
    let colours: [UInt32]
    /// The invitation card's paper and ink.
    let paper: UInt32
    let ink: UInt32
    /// Little pictures round the card's border and drifting in the aquarium.
    let motifs: [String]
    /// The aquarium's look.
    let sand: SandKind
    let water: UInt32
    /// An idea for each kind of thing to make.
    let prompts: [ArtCategory: String]
    /// The short story ▶ Play shows: 5 scenes.
    let story: [Scene]

    static let daysBefore = 7
    static let daysAfter = 14
    /// How far ahead "Coming up" looks.
    static let comingUpDays = 60

    // MARK: Dates

    /// One year's go of a theme.
    struct Occurrence: Equatable {
        let year: Int
        let first: Date
        let last: Date
        /// The first and last day a new aquarium can be built.
        let opens: Date
        let closes: Date
    }

    func occurrence(year: Int) -> Occurrence? {
        let cal = Calendar.current
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date { Day(y: y, m: m, d: d).date }
        let first: Date, last: Date
        var isSeason = false
        switch when {
        case let .fixed(m, d, toM, toD):
            first = day(year, m, d)
            last = day(toM < m ? year + 1 : year, toM, toD)
        case let .table(years):
            guard let days = years[year], let a = days.first, let b = days.last else { return nil }
            first = a.date
            last = b.date
        case let .season(m, d, toM, toD):
            first = day(year, m, d)
            last = day(toM < m ? year + 1 : year, toM, toD)
            isSeason = true
        }
        let opens = isSeason ? first : cal.date(byAdding: .day, value: -Self.daysBefore, to: first) ?? first
        let closes = isSeason ? last : cal.date(byAdding: .day, value: Self.daysAfter, to: last) ?? last
        return Occurrence(year: year, first: first, last: last, opens: opens, closes: closes)
    }

    /// The go that matters today: the one open now, or else the next one.
    func current(on today: Date) -> Occurrence? {
        let y = Calendar.current.component(.year, from: today)
        let day = Calendar.current.startOfDay(for: today)
        return [y - 1, y, y + 1].compactMap { occurrence(year: $0) }.first { $0.closes >= day }
    }

    func isOpen(on today: Date) -> Bool {
        guard let o = current(on: today) else { return false }
        let day = Calendar.current.startOfDay(for: today)
        return o.opens <= day && day <= o.closes
    }

    /// Days until it opens (0 if it's open).
    func daysUntilOpen(on today: Date) -> Int? {
        guard let o = current(on: today) else { return nil }
        let day = Calendar.current.startOfDay(for: today)
        return max(0, Calendar.current.dateComponents([.day], from: day, to: o.opens).day ?? 0)
    }

    /// "8 November" or "13–15 January" (the festival itself, not the window).
    func dateText(on today: Date) -> String {
        guard let o = current(on: today) else { return "" }
        if kind == .season {
            return "\(Self.dayMonth(o.first)) to \(Self.dayMonth(o.last))"
        }
        if Calendar.current.isDate(o.first, inSameDayAs: o.last) { return Self.dayMonth(o.first) }
        let sameMonth = Calendar.current.component(.month, from: o.first) == Calendar.current.component(.month, from: o.last)
        if sameMonth {
            return "\(Calendar.current.component(.day, from: o.first))–\(Self.dayMonth(o.last))"
        }
        return "\(Self.dayMonth(o.first)) – \(Self.dayMonth(o.last))"
    }

    private static func dayMonth(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide))
    }

    // MARK: The list

    static func find(_ id: String?) -> ThemeDay? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    /// Open now, in date order (neutral: the calendar decides, not us).
    static func openNow(on today: Date) -> [ThemeDay] {
        all.filter { $0.isOpen(on: today) }
            .sorted { ($0.current(on: today)?.first ?? .distantFuture) < ($1.current(on: today)?.first ?? .distantFuture) }
    }

    /// Opening within the next 60 days, nearest first.
    static func comingUp(on today: Date) -> [ThemeDay] {
        all.compactMap { theme -> (ThemeDay, Int)? in
            guard !theme.isOpen(on: today), let days = theme.daysUntilOpen(on: today),
                  days > 0, days <= comingUpDays else { return nil }
            return (theme, days)
        }
        .sorted { $0.1 < $1.1 }
        .map(\.0)
    }

    /// The colour pill on the drawing page: the theme's colours, then black and white.
    var swatches: [Palette.Swatch] {
        let named = colours.map { hex in
            Palette.swatch(for: hex) ?? Palette.Swatch(name: name, hex: hex, isLight: Self.isLight(hex))
        }
        let basics = [0x1F1F24, 0xFFFFFF].compactMap { hex in Palette.swatch(for: UInt32(hex)) }
        return named + basics.filter { b in !named.contains { $0.hex == b.hex } }
    }

    private static func isLight(_ hex: UInt32) -> Bool {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 170
    }
}

// MARK: - The themes
// Dates that move (lunar festivals) must be checked every year against the
// official government holiday list before their window opens.

extension ThemeDay {
    static let all: [ThemeDay] = [
        diwali, uttarakhandDay, childrensDay, guruNanakJayanti, navyDay,
        hanukkah, christmas, winter, harvestKites, republicDay,
    ]

    static let diwali = ThemeDay(
        id: "diwali", name: "Diwali", emoji: "🪔", kind: .festival,
        line: "The festival of lights.", greeting: "Shubh Deepavali",
        when: .table([2026: [Day(y: 2026, m: 11, d: 8)], 2027: [Day(y: 2027, m: 10, d: 29)]]),
        colours: [0xFFC93C, 0xFF8A4C, 0xC9372C, 0x8E3FB8, 0xFF5C8A],
        paper: 0xFFF4DC, ink: 0x8A2B12,
        motifs: ["🪔", "✨", "🌼", "🪔", "✨"],
        sand: .golden, water: 0x3A1F5C,
        prompts: [.fish: "A fish that glows like a diya", .plant: "A rangoli coral", .decor: "A floating lantern"],
        story: [
            Scene(art: ["🪔", "✨", "🪔"], text: "This is Diwali, the festival of lights!"),
            Scene(art: ["🌑", "➡️", "🌟"], text: "People celebrate light winning over darkness, and good winning over bad."),
            Scene(art: ["🪔", "🌸", "🎨"], text: "Families light little clay lamps called diyas, and make bright rangoli patterns at the door."),
            Scene(art: ["🍬", "🎁", "🤝"], text: "They share sweets with friends and neighbours. It's a time to make others happy."),
            Scene(art: ["🐠", "🪔", "✨"], text: "What would a fish that glows like a diya look like? Let's build a Diwali aquarium!"),
        ])

    static let uttarakhandDay = ThemeDay(
        id: "uttarakhand-day", name: "Uttarakhand Day", emoji: "🏔️", kind: .state,
        line: "The birthday of the land of mountains.", greeting: "Happy Uttarakhand Day",
        when: .fixed(m: 11, d: 9, toM: 11, toD: 9),
        colours: [0x5B8DEF, 0x2E7D4A, 0x5CC46B, 0xF4F1E6, 0x8E7CF0],
        paper: 0xEEF6FF, ink: 0x1F4E79,
        motifs: ["🏔️", "🌲", "🪶", "🌸", "🏔️"],
        sand: .white, water: 0x2E6FA8,
        prompts: [.fish: "A fish with monal-bird feathers", .plant: "A Brahma Kamal flower", .decor: "A little mountain hut"],
        story: [
            Scene(art: ["🏔️", "🎂", "🏔️"], text: "On 9 November, Uttarakhand celebrates its birthday. It became its own state in the year 2000."),
            Scene(art: ["🏔️", "❄️", "🌲"], text: "It's a land of high mountains, snowy peaks and tall pine forests."),
            Scene(art: ["💧", "🏞️", "🌊"], text: "Two great rivers, the Ganga and the Yamuna, begin their journey here, high in the mountains."),
            Scene(art: ["🦚", "🪷", "🦌"], text: "It has its own bird, the shiny Himalayan monal, its own flower, the Brahma Kamal, and its own animal, the musk deer."),
            Scene(art: ["🔍", "🏔️", "🎨"], text: "Let's discover the animals, plants and art of Uttarakhand, and make your very own!"),
        ])

    static let childrensDay = ThemeDay(
        id: "childrens-day", name: "Children's Day", emoji: "🎈", kind: .national,
        line: "A whole day for children like you.", greeting: "Happy Children's Day",
        when: .fixed(m: 11, d: 14, toM: 11, toD: 14),
        colours: [0xFF5C8A, 0xFFC93C, 0x5B8DEF, 0x5CC46B, 0x8E7CF0],
        paper: 0xFFF7FB, ink: 0x6B2A7A,
        motifs: ["🎈", "⭐", "🎨", "🎈", "🪁"],
        sand: .pink, water: 0x4FC3D9,
        prompts: [.fish: "A fish that is just like you", .plant: "A balloon plant", .decor: "A tiny playground"],
        story: [
            Scene(art: ["🎈", "🧒", "🎈"], text: "On 14 November, India celebrates Children's Day!"),
            Scene(art: ["🎂", "🌹", "📖"], text: "It's the birthday of Jawaharlal Nehru, India's first Prime Minister, who loved children very much."),
            Scene(art: ["🏫", "🎭", "⚽"], text: "Schools have games, shows and fun. Sometimes the teachers even perform for the children!"),
            Scene(art: ["💭", "🌈", "⭐"], text: "It reminds everyone that every child's ideas and dreams matter."),
            Scene(art: ["🐠", "🎈", "🧒"], text: "What would a fish that is just like you look like? Let's build it!"),
        ])

    static let guruNanakJayanti = ThemeDay(
        id: "guru-nanak-jayanti", name: "Guru Nanak Jayanti", emoji: "✨", kind: .festival,
        line: "Gurpurab: a day of light and sharing.", greeting: "Gurpurab diyan lakh lakh vadhaiyan",
        when: .table([2026: [Day(y: 2026, m: 11, d: 24)], 2027: [Day(y: 2027, m: 11, d: 14)]]),
        colours: [0xFF8A4C, 0xFFC93C, 0x1F4E9E, 0xFFFFFF, 0x5B8DEF],
        paper: 0xFFF8EC, ink: 0x1F3E7A,
        motifs: ["✨", "🪔", "🌼", "✨", "🪔"],
        sand: .white, water: 0x1F3E7A,
        prompts: [.fish: "A fish carrying a little lamp", .plant: "A garden of lights", .decor: "A langar plate to share"],
        story: [
            Scene(art: ["✨", "🪔", "✨"], text: "This is Gurpurab, the birthday of Guru Nanak Dev Ji."),
            Scene(art: ["🤝", "❤️", "🌍"], text: "He taught that everyone is equal, that we should be honest, and that we should share with others."),
            Scene(art: ["🪔", "🎶", "✨"], text: "Gurdwaras glow with lights, and people sing beautiful hymns called shabads."),
            Scene(art: ["🍲", "🫓", "🤲"], text: "In the langar, everyone sits together and shares a free meal. Anyone is welcome."),
            Scene(art: ["🐟", "🪔", "🌼"], text: "Can you make a garden of lights, or a fish carrying a little lamp?"),
        ])

    static let navyDay = ThemeDay(
        id: "navy-day", name: "Navy Day", emoji: "⚓", kind: .national,
        line: "Thank you to the sailors of our seas.", greeting: "Happy Navy Day",
        when: .fixed(m: 12, d: 4, toM: 12, toD: 4),
        colours: [0x1F3E7A, 0xFFFFFF, 0x5B8DEF, 0xC9372C, 0xFFC93C],
        paper: 0xF1F6FF, ink: 0x14305E,
        motifs: ["⚓", "🚢", "🌊", "⚓", "🧭"],
        sand: .white, water: 0x1F4E9E,
        prompts: [.fish: "A submarine fish", .plant: "A seaweed flag", .decor: "A little lighthouse"],
        story: [
            Scene(art: ["⚓", "🇮🇳", "⚓"], text: "On 4 December, India celebrates Navy Day."),
            Scene(art: ["🌊", "🗺️", "🌊"], text: "India has a very long coastline, with seas on three sides."),
            Scene(art: ["🚢", "⛴️", "🌊"], text: "The sailors of the Indian Navy look after our seas, our ships and our islands."),
            Scene(art: ["🙏", "🌊", "⭐"], text: "Today we say thank you to them for keeping the oceans safe."),
            Scene(art: ["🐟", "⚓", "🌊"], text: "What would a submarine fish look like? Let's build an ocean aquarium!"),
        ])

    static let hanukkah = ThemeDay(
        id: "hanukkah", name: "Hanukkah", emoji: "🕎", kind: .festival,
        line: "Eight nights of light.", greeting: "Happy Hanukkah",
        when: .table([2026: [Day(y: 2026, m: 12, d: 5), Day(y: 2026, m: 12, d: 12)],
                      2027: [Day(y: 2027, m: 12, d: 25), Day(y: 2028, m: 1, d: 1)]]),
        colours: [0x1F4E9E, 0x5B8DEF, 0xFFC93C, 0xFFFFFF, 0x9AA5B1],
        paper: 0xF3F7FF, ink: 0x1F3E7A,
        motifs: ["🕎", "✨", "⭐", "🕯️", "✨"],
        sand: .white, water: 0x23407A,
        prompts: [.fish: "A fish with eight little lights", .plant: "A candle-flame plant", .decor: "A spinning dreidel"],
        story: [
            Scene(art: ["🕎", "✨", "🕎"], text: "This is Hanukkah, the Jewish festival of lights. It lasts eight nights."),
            Scene(art: ["🫒", "🕯️", "8️⃣"], text: "It remembers an old story of a little lamp oil that kept burning for eight whole days."),
            Scene(art: ["🕯️", "🕎", "✨"], text: "Each night, families light one more candle on a special lamp, until all eight are glowing."),
            Scene(art: ["🥔", "🍩", "🎲"], text: "They eat fried treats like potato pancakes, and play with a spinning top called a dreidel."),
            Scene(art: ["🐟", "🕯️", "✨"], text: "Can you make a fish with eight little lights? Let's build a Hanukkah aquarium!"),
        ])

    // Designed screen by screen in docs/Theme_Christmas.md (the template for every theme).
    static let christmas = ThemeDay(
        id: "christmas", name: "Christmas", emoji: "🎄", kind: .festival,
        line: "A day of stars, gifts and giving.", greeting: "Merry Christmas",
        when: .fixed(m: 12, d: 25, toM: 12, toD: 25),
        colours: [0xC9372C, 0x2E7D4A, 0xFFC93C, 0xFFFFFF, 0x1F3E7A, 0xA4161A, 0xC0C7D0],
        paper: 0xFFFDF8, ink: 0x8E1B1B,
        motifs: ["❄️", "⭐", "🌿", "❄️", "🔔"],
        sand: .white, water: 0x173A63,
        // Only for the empty-tank hint on Home; the drawing page uses the 💡 idea dice instead.
        prompts: [.fish: "Tap 💡 for an idea", .plant: "Tap 💡 for an idea", .decor: "Tap 💡 for an idea"],
        story: [
            Scene(art: ["❄️", "🏘️", "❄️"], text: "This is Christmas. It comes every year on 25 December."),
            Scene(art: ["✨", "⭐", "✨"], text: "Christians celebrate the birth of Jesus, who taught people to love and be kind to one another. A bright star in the sky is part of the story."),
            Scene(art: ["🌟", "🎄", "🎁"], text: "In India, many homes hang a big glowing paper star. People decorate a tree with lights and bells, and share gifts and plum cake with friends and neighbours."),
            Scene(art: ["🤲", "🎁", "🏠"], text: "Christmas is a time for giving, and for making the people around you happy."),
            Scene(art: ["🌊", "⭐", "🌊"], text: "Now imagine… if the sea had Christmas, what would it look like?"),
        ])

    static let winter = ThemeDay(
        id: "winter", name: "Winter", emoji: "❄️", kind: .season,
        line: "Cosy, foggy, chilly days.", greeting: "Hello, Winter!",
        when: .season(m: 12, d: 1, toM: 1, toD: 31),
        colours: [0x5B8DEF, 0x7FE0C4, 0xBFEFFF, 0x8E7CF0, 0xFFFFFF],
        paper: 0xF4FAFF, ink: 0x1F4E79,
        motifs: ["❄️", "⛄", "🧣", "❄️", "☕"],
        sand: .white, water: 0x5C8FB8,
        prompts: [.fish: "A fish in a warm woolly scarf", .plant: "An icicle plant", .decor: "A little snowman"],
        story: [
            Scene(art: ["❄️", "🌫️", "❄️"], text: "It's winter! In many parts of India the mornings are foggy and chilly."),
            Scene(art: ["🧣", "🧤", "🧥"], text: "Out come the sweaters, scarves and warm blankets."),
            Scene(art: ["🏔️", "❄️", "⛄"], text: "High up in the mountains, snow falls and covers everything in white."),
            Scene(art: ["🦩", "🦢", "🏞️"], text: "Birds fly in from far-away cold countries to spend the winter at India's lakes."),
            Scene(art: ["🐟", "🧣", "❄️"], text: "What would a fish in a warm woolly scarf look like? Let's build a winter aquarium!"),
        ])

    static let harvestKites = ThemeDay(
        id: "harvest-kites", name: "Harvest Kites", emoji: "🪁", kind: .festival,
        line: "Lohri, Makar Sankranti, Pongal and Magh Bihu.", greeting: "Happy Harvest!",
        when: .table([2027: [Day(y: 2027, m: 1, d: 13), Day(y: 2027, m: 1, d: 15)],
                      2028: [Day(y: 2028, m: 1, d: 13), Day(y: 2028, m: 1, d: 15)]]),
        colours: [0x5B8DEF, 0xFFC93C, 0xFF8A4C, 0x5CC46B, 0xE84545],
        paper: 0xFFFBEA, ink: 0x7A4A12,
        motifs: ["🪁", "🌾", "☀️", "🪁", "🍚"],
        sand: .golden, water: 0x4FA3D9,
        prompts: [.fish: "A kite-shaped fish", .plant: "A sugarcane plant", .decor: "A pot of Pongal"],
        story: [
            Scene(art: ["☀️", "🌾", "☀️"], text: "In the middle of January the winter harvest is ready, and all of India says thank you to the sun!"),
            Scene(art: ["🔥", "🥜", "🎶"], text: "In Punjab, people sing and dance around the Lohri bonfire."),
            Scene(art: ["🍚", "🏺", "🐄"], text: "In Tamil Nadu, families cook sweet Pongal rice in clay pots and thank the cows and the farmers."),
            Scene(art: ["🪁", "🪁", "🪁"], text: "In Gujarat and many other places, the sky fills with kites for Makar Sankranti. In Assam, it's Magh Bihu!"),
            Scene(art: ["🐟", "🪁", "🌾"], text: "One harvest, many ways to celebrate. Can you make a kite-shaped fish?"),
        ])

    static let republicDay = ThemeDay(
        id: "republic-day", name: "Republic Day", emoji: "🇮🇳", kind: .national,
        line: "The day India's Constitution began.", greeting: "Happy Republic Day",
        when: .fixed(m: 1, d: 26, toM: 1, toD: 26),
        colours: [0xFF8A4C, 0xFFFFFF, 0x2E7D4A, 0x1F3E7A, 0x5CC46B],
        paper: 0xFFFFFF, ink: 0x1F3E7A,
        motifs: ["🇮🇳", "🎖️", "🥁", "🇮🇳", "🎺"],
        sand: .white, water: 0x3D8FC4,
        prompts: [.fish: "A tricolour parade fish", .plant: "A saffron, white and green plant", .decor: "A flag on a little sandcastle"],
        story: [
            Scene(art: ["🇮🇳", "📜", "🇮🇳"], text: "On 26 January 1950, India's Constitution began. That's why we celebrate Republic Day!"),
            Scene(art: ["📜", "⚖️", "🤝"], text: "The Constitution is India's big book of rules. It says every person is equal and free."),
            Scene(art: ["🎖️", "🥁", "🎺"], text: "In New Delhi there's a grand parade, with marching bands and colourful floats from every state."),
            Scene(art: ["🐅", "🦚", "🪷"], text: "India has symbols that belong to every Indian: the tiger, the peacock, the lotus, and even a river dolphin!"),
            Scene(art: ["🔍", "🇮🇳", "🐬"], text: "Let's discover India's symbols, and make your very own!"),
        ])
}

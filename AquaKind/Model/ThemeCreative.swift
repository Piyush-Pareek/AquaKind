import SwiftUI

/// How a theme guides the child to *think*, never to *copy*
/// (docs/Theme_Christmas.md, sections 0 and 8):
/// - the drawing page opens blank (no fixed prompt);
/// - 💡 rolls an idea: one real thing from the theme × one fun twist,
///   with a follow-up question, so two kids rarely get the same spark;
/// - the outlines become **starter pieces** (simple shapes of real things
///   to build on), never a finished fish;
/// - the celebration uses the theme's own names.
/// A theme without this keeps the older fixed prompts (`ThemeDay.prompts`).
struct ThemeCreative {
    /// A real thing from the theme's story: the spark for an idea.
    struct Thing: Hashable {
        /// How it reads inside an idea: "a **bell** fish".
        let word: String
        /// Stand-in picture until the real illustrations are drawn.
        let picture: String
    }

    let things: [Thing]
    let pieces: [ThemePiece]
    let names: [String]
    /// Said once when the fresh aquarium fills up.
    let arrivalLine: String
    /// The ⭐ moment button in the aquarium.
    let momentTitle: String
    let momentSymbol: String
    /// 🌀 Squiggle start: the colours its random squiggle is drawn in.
    var squiggleColours: [UInt32] = []
    /// Something gently falling in the aquarium (snow for Christmas), instead
    /// of the shared motifs drifting up.
    var falling: String? = nil
}

/// A fun twist, shared by every theme (written once).
struct IdeaTwist: Hashable {
    let words: String
    let emoji: String
    /// Asked after the idea, so the child adds detail.
    let question: String

    static let all: [IdeaTwist] = [
        IdeaTwist(words: "that's giant", emoji: "🐘", question: "What's tiny next to it?"),
        IdeaTwist(words: "that's a tiny baby", emoji: "🍼", question: "Who looks after it?"),
        IdeaTwist(words: "that's sleepy", emoji: "😴", question: "Where does it sleep? What does it dream about?"),
        IdeaTwist(words: "with three tails", emoji: "✨", question: "What does it do with all those tails?"),
        IdeaTwist(words: "that's upside down", emoji: "🙃", question: "What does the world look like to it?"),
        IdeaTwist(words: "that's shy", emoji: "🙈", question: "Where does it hide?"),
        IdeaTwist(words: "that sings", emoji: "🎵", question: "What does its song look like?"),
        IdeaTwist(words: "that's in a hurry", emoji: "💨", question: "Where is it rushing off to?"),
        IdeaTwist(words: "that's made of sweets", emoji: "🍬", question: "Which part would you eat first?"),
        IdeaTwist(words: "that glows in the dark", emoji: "🌟", question: "What does it light up?"),
    ]
}

/// One rolled idea: a thing × a twist, worded for what the child is making.
struct ThemeIdea: Equatable {
    let thing: ThemeCreative.Thing
    let twist: IdeaTwist
    /// The thing is the one the child chose to make (Discover & Build): only
    /// the twist was rolled, so it reads "a starfish that's sleepy".
    var kept = false

    func text(for category: ArtCategory) -> String {
        let a = Self.article(thing.word)
        if kept { return "\(a) \(thing.word) \(twist.words)" }
        switch category {
        case .fish: return "\(a) \(thing.word) fish \(twist.words)"
        case .plant: return "\(a) \(thing.word) plant \(twist.words)"
        case .decor: return "\(a) \(thing.word) for the sea \(twist.words)"
        }
    }

    /// "a" or "an".
    static func article(_ word: String) -> String {
        guard let first = word.lowercased().first else { return "a" }
        return "aeiou".contains(first) ? "an" : "a"
    }

    /// A new roll, never the same as the last one. With `keep`, the thing
    /// stays (the one being made) and only the twist is rolled.
    static func roll(from creative: ThemeCreative, not last: ThemeIdea?, keep: ThemeCreative.Thing? = nil) -> ThemeIdea? {
        if let keep {
            let twists = IdeaTwist.all.filter { $0 != last?.twist }
            guard let twist = twists.randomElement() ?? IdeaTwist.all.randomElement() else { return nil }
            return ThemeIdea(thing: keep, twist: twist, kept: true)
        }
        guard !creative.things.isEmpty else { return nil }
        for _ in 0..<12 {
            guard let thing = creative.things.randomElement(), let twist = IdeaTwist.all.randomElement() else { break }
            let idea = ThemeIdea(thing: thing, twist: twist)
            if idea != last { return idea }
        }
        return last
    }
}

/// A starter piece: a simple shape of a real thing to build a creature on
/// (add fins to the bell, a tail to the gift). Never a finished fish.
enum ThemePiece: String, CaseIterable, Hashable {
    case star, bell, gift, tree, candle
    // Discover & Build (docs/Theme_Discover.md): Uttarakhand Day and Republic Day.
    case mountain, flower, lotus, wheel, flag

    var title: String {
        switch self {
        case .star: "Star"
        case .bell: "Bell"
        case .gift: "Gift"
        case .tree: "Tree"
        case .candle: "Candle"
        case .mountain: "Mountain"
        case .flower: "Flower"
        case .lotus: "Lotus"
        case .wheel: "Wheel"
        case .flag: "Flag"
        }
    }

    /// The box every piece is drawn in.
    static let box = CGRect(x: 0, y: 0, width: 200, height: 200)

    var path: Path {
        var p = Path()
        switch self {
        case .star:
            let c = CGPoint(x: 100, y: 105)
            for i in 0..<10 {
                let r: CGFloat = i.isMultiple(of: 2) ? 92 : 38
                let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let pt = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        case .bell:
            p.addEllipse(in: CGRect(x: 90, y: 6, width: 20, height: 20))
            p.move(to: CGPoint(x: 100, y: 26))
            p.addCurve(to: CGPoint(x: 34, y: 158), control1: CGPoint(x: 52, y: 26), control2: CGPoint(x: 46, y: 120))
            p.addLine(to: CGPoint(x: 166, y: 158))
            p.addCurve(to: CGPoint(x: 100, y: 26), control1: CGPoint(x: 154, y: 120), control2: CGPoint(x: 148, y: 26))
            p.closeSubpath()
            p.addRoundedRect(in: CGRect(x: 22, y: 158, width: 156, height: 16), cornerSize: CGSize(width: 8, height: 8))
            p.addEllipse(in: CGRect(x: 86, y: 172, width: 28, height: 24))
        case .gift:
            p.addRect(CGRect(x: 30, y: 82, width: 140, height: 108))
            p.addRect(CGRect(x: 22, y: 58, width: 156, height: 26))
            p.move(to: CGPoint(x: 100, y: 58)); p.addLine(to: CGPoint(x: 100, y: 190))
            // The bow: two loops.
            p.move(to: CGPoint(x: 100, y: 58))
            p.addCurve(to: CGPoint(x: 100, y: 58), control1: CGPoint(x: 50, y: 4), control2: CGPoint(x: 40, y: 58))
            p.move(to: CGPoint(x: 100, y: 58))
            p.addCurve(to: CGPoint(x: 100, y: 58), control1: CGPoint(x: 150, y: 4), control2: CGPoint(x: 160, y: 58))
        case .tree:
            for (top, bottom, half) in [(CGFloat(8), CGFloat(70), CGFloat(44)), (40, 112, 64), (78, 158, 86)] {
                p.move(to: CGPoint(x: 100, y: top))
                p.addLine(to: CGPoint(x: 100 + half, y: bottom))
                p.addLine(to: CGPoint(x: 100 - half, y: bottom))
                p.closeSubpath()
            }
            p.addRect(CGRect(x: 86, y: 158, width: 28, height: 34))
        case .candle:
            p.addRoundedRect(in: CGRect(x: 66, y: 70, width: 68, height: 124), cornerSize: CGSize(width: 10, height: 10))
            // The flame: a little drop.
            p.move(to: CGPoint(x: 100, y: 6))
            p.addCurve(to: CGPoint(x: 100, y: 60), control1: CGPoint(x: 70, y: 36), control2: CGPoint(x: 78, y: 60))
            p.addCurve(to: CGPoint(x: 100, y: 6), control1: CGPoint(x: 122, y: 60), control2: CGPoint(x: 130, y: 36))
            p.closeSubpath()
            p.move(to: CGPoint(x: 100, y: 60)); p.addLine(to: CGPoint(x: 100, y: 70))
        case .mountain:
            // A big peak and a smaller one, with a snow cap.
            p.move(to: CGPoint(x: 8, y: 186))
            p.addLine(to: CGPoint(x: 82, y: 30))
            p.addLine(to: CGPoint(x: 122, y: 96))
            p.addLine(to: CGPoint(x: 146, y: 70))
            p.addLine(to: CGPoint(x: 194, y: 186))
            p.closeSubpath()
            p.move(to: CGPoint(x: 60, y: 76))
            p.addLine(to: CGPoint(x: 82, y: 30))
            p.addLine(to: CGPoint(x: 104, y: 66))
            p.addLine(to: CGPoint(x: 92, y: 76))
            p.addLine(to: CGPoint(x: 82, y: 64))
            p.addLine(to: CGPoint(x: 72, y: 80))
            p.closeSubpath()
        case .flower:
            // Six round petals round a middle, on a stem with a leaf.
            let c = CGPoint(x: 100, y: 72)
            for i in 0..<6 {
                let a = CGFloat(i) * .pi / 3
                let pc = CGPoint(x: c.x + 36 * cos(a), y: c.y + 36 * sin(a))
                p.addEllipse(in: CGRect(x: pc.x - 26, y: pc.y - 26, width: 52, height: 52))
            }
            p.addEllipse(in: CGRect(x: c.x - 22, y: c.y - 22, width: 44, height: 44))
            p.move(to: CGPoint(x: 100, y: 130)); p.addLine(to: CGPoint(x: 100, y: 196))
            p.move(to: CGPoint(x: 100, y: 170))
            p.addQuadCurve(to: CGPoint(x: 140, y: 148), control: CGPoint(x: 134, y: 176))
            p.addQuadCurve(to: CGPoint(x: 100, y: 170), control: CGPoint(x: 112, y: 146))
        case .lotus:
            // Pointed petals fanning up from a flat base.
            for (dx, h, w) in [(CGFloat(0), CGFloat(120), CGFloat(34)), (-46, 96, 32), (46, 96, 32), (-82, 62, 28), (82, 62, 28)] {
                let base = CGPoint(x: 100 + dx * 0.55, y: 168)
                let tip = CGPoint(x: 100 + dx, y: 168 - h)
                p.move(to: base)
                p.addQuadCurve(to: tip, control: CGPoint(x: base.x - w, y: base.y - h * 0.55))
                p.addQuadCurve(to: base, control: CGPoint(x: base.x + w, y: base.y - h * 0.55))
            }
            p.addRoundedRect(in: CGRect(x: 30, y: 168, width: 140, height: 16), cornerSize: CGSize(width: 8, height: 8))
        case .wheel:
            // A wheel with 24 spokes (like the Ashoka Chakra).
            let c = CGPoint(x: 100, y: 100)
            p.addEllipse(in: CGRect(x: 10, y: 10, width: 180, height: 180))
            p.addEllipse(in: CGRect(x: 86, y: 86, width: 28, height: 28))
            for i in 0..<24 {
                let a = CGFloat(i) * .pi / 12
                p.move(to: CGPoint(x: c.x + 14 * cos(a), y: c.y + 14 * sin(a)))
                p.addLine(to: CGPoint(x: c.x + 90 * cos(a), y: c.y + 90 * sin(a)))
            }
        case .flag:
            // A pole and a flag with three stripes and a wheel.
            p.addRect(CGRect(x: 22, y: 10, width: 10, height: 186))
            p.addRect(CGRect(x: 32, y: 20, width: 150, height: 102))
            p.move(to: CGPoint(x: 32, y: 54)); p.addLine(to: CGPoint(x: 182, y: 54))
            p.move(to: CGPoint(x: 32, y: 88)); p.addLine(to: CGPoint(x: 182, y: 88))
            p.addEllipse(in: CGRect(x: 94, y: 58, width: 26, height: 26))
        }
        return p
    }
}

// MARK: - Which themes have it

extension ThemeDay {
    /// The creative guidance for this theme (nil = older fixed prompts).
    var creative: ThemeCreative? { ThemeCreative.byTheme[id] }
}

extension ThemeCreative {
    static let byTheme: [String: ThemeCreative] = [
        "christmas": christmas,
    ]

    /// Every thing comes from the Christmas story (docs/Theme_Christmas.md §5, §8.3).
    static let christmas = ThemeCreative(
        things: [
            Thing(word: "star", picture: "⭐"),
            Thing(word: "paper-star lantern", picture: "🌟"),
            Thing(word: "Christmas tree", picture: "🎄"),
            Thing(word: "bell", picture: "🔔"),
            Thing(word: "gift", picture: "🎁"),
            Thing(word: "candle", picture: "🕯️"),
            Thing(word: "plum cake", picture: "🍰"),
            Thing(word: "snowflake", picture: "❄️"),
            Thing(word: "fairy-light", picture: "✨"),
        ],
        pieces: [.star, .bell, .gift, .tree, .candle],
        names: ["Twinkle", "Jingle", "Tara", "Noel", "Sparkle", "Bell", "Snowy", "Merry", "Tinsel", "Cookie"],
        arrivalLine: "This is your Christmas aquarium. Let's fill it!",
        momentTitle: "Lights",
        momentSymbol: "star.fill",
        squiggleColours: [0xC9372C, 0x2E7D4A, 0xE0A800],
        falling: "❄️")
}

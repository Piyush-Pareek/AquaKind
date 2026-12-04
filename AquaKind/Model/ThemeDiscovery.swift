import Foundation

/// Discover & Build (docs/Theme_Discover.md): every theme has its own real
/// things (animals, plants, decorations). The child learns one true fact
/// about each, then makes their own version in the theme aquarium.
/// We show *what* the thing is; *how* theirs looks is up to them.
struct ThemeDiscovery {
    /// "Things of Uttarakhand".
    let title: String
    /// Shown when every thing has been made.
    let allDone: String
    let things: [Discovery]

    func things(of kind: ArtCategory) -> [Discovery] { things.filter { $0.kind == kind } }
    func find(_ id: String?) -> Discovery? { things.first { $0.id == id } }
}

/// One real thing to discover and make.
struct Discovery: Identifiable, Hashable {
    let id: String
    let name: String
    /// Stand-in picture until the real illustrations are drawn.
    let picture: String
    /// What it becomes in the tank: creatures swim, plants grow, decorations sit.
    let kind: ArtCategory
    /// One true, short fact ("Did you know?…"). Checked before release.
    let fact: String
    /// A question that asks the child to choose (colours, size, who lives there).
    let question: String
    /// A simple starting shape for the drawing page, if there is one.
    var piece: ThemePiece? = nil

    /// "Your own Himalayan monal".
    var yourOwn: String { "Your own \(name)" }
}

extension ArtCategory {
    /// The Discover board's row titles.
    var discoverTitle: String {
        switch self {
        case .fish: "Creatures"
        case .plant: "Plants"
        case .decor: "Decorations"
        }
    }

    var discoverEmoji: String {
        switch self {
        case .fish: "🐾"
        case .plant: "🌿"
        case .decor: "🏠"
        }
    }
}

extension ThemeDay {
    /// The theme's things to discover (nil = this theme doesn't have them yet).
    var discovery: ThemeDiscovery? { ThemeDiscovery.byTheme[id] }
}

// MARK: - The three complete themes

extension ThemeDiscovery {
    static let byTheme: [String: ThemeDiscovery] = [
        "uttarakhand-day": uttarakhand,
        "republic-day": republicDay,
        "christmas": christmas,
    ]

    static let uttarakhand = ThemeDiscovery(
        title: "Things of Uttarakhand",
        allDone: "You discovered all of Uttarakhand! 🎉",
        things: [
            Discovery(id: "monal", name: "Himalayan monal", picture: "🦚", kind: .fish,
                      fact: "The monal is Uttarakhand's state bird. The male's feathers shine in many bright colours, like a rainbow.",
                      question: "What colours will your monal be?"),
            Discovery(id: "musk-deer", name: "musk deer", picture: "🦌", kind: .fish,
                      fact: "The musk deer is Uttarakhand's state animal. It has no antlers. Instead, the male has two long teeth that peek out of its mouth.",
                      question: "What would a musk deer of the sea look like?"),
            Discovery(id: "snow-leopard", name: "snow leopard", picture: "🐆", kind: .fish,
                      fact: "Snow leopards live high in the snowy mountains. Their long, fluffy tail helps keep them warm.",
                      question: "How would your snow leopard keep warm in the sea?"),
            Discovery(id: "mahseer", name: "golden mahseer", picture: "🐟", kind: .fish,
                      fact: "The mahseer is a big, strong golden fish that lives in the fast mountain rivers.",
                      question: "How big will your mahseer be?"),
            Discovery(id: "brahma-kamal", name: "Brahma Kamal", picture: "🪷", kind: .plant,
                      fact: "The Brahma Kamal is Uttarakhand's state flower. It grows high up in the mountains, close to the snow.",
                      question: "What would a Brahma Kamal under the sea look like?", piece: .flower),
            Discovery(id: "buransh", name: "buransh tree", picture: "🌺", kind: .plant,
                      fact: "The buransh (rhododendron) is the state tree. In spring it is covered in bright red flowers, and people make a juice from them.",
                      question: "How many flowers will your buransh have?", piece: .flower),
            Discovery(id: "deodar", name: "deodar tree", picture: "🌲", kind: .plant,
                      fact: "Deodars are tall trees with soft green needles that grow on the mountain slopes.",
                      question: "How tall will your deodar grow?", piece: .tree),
            Discovery(id: "aipan", name: "Aipan art", picture: "🎨", kind: .decor,
                      fact: "Aipan is a folk art from Kumaon: white patterns painted on red earth, made with rice paste.",
                      question: "What pattern will you make?"),
            Discovery(id: "stone-house", name: "pahadi stone house", picture: "🏡", kind: .decor,
                      fact: "Many houses in the mountains have roofs made of flat stone slates.",
                      question: "Who lives in your stone house?"),
            Discovery(id: "peak", name: "snowy peak", picture: "🏔️", kind: .decor,
                      fact: "Nanda Devi, in Uttarakhand, is one of the highest mountains in India.",
                      question: "What lives on top of your mountain?", piece: .mountain),
        ])

    static let republicDay = ThemeDiscovery(
        title: "India's symbols",
        allDone: "You discovered all of India's symbols! 🎉",
        things: [
            Discovery(id: "river-dolphin", name: "Ganges river dolphin", picture: "🐬", kind: .fish,
                      fact: "It is India's national aquatic animal. The river dolphin can hardly see, so it finds its way by making sounds and listening for the echo.",
                      question: "What sound will your dolphin make?"),
            Discovery(id: "tiger", name: "Bengal tiger", picture: "🐅", kind: .fish,
                      fact: "The tiger is India's national animal. Every tiger has its own stripes: no two tigers look the same.",
                      question: "What will your tiger's stripes look like?"),
            Discovery(id: "peacock", name: "peacock", picture: "🦚", kind: .fish,
                      fact: "The peacock is India's national bird. It opens its long tail feathers like a giant fan, and each one has an \"eye\" on it.",
                      question: "What will your peacock's tail look like?"),
            Discovery(id: "lotus", name: "lotus", picture: "🪷", kind: .plant,
                      fact: "The lotus is India's national flower. It grows out of muddy water, yet its flower comes out clean and bright.",
                      question: "What colour will your lotus be?", piece: .lotus),
            Discovery(id: "banyan", name: "banyan tree", picture: "🌳", kind: .plant,
                      fact: "The banyan is India's national tree. It sends roots down from its branches, so one tree can grow as big as a forest.",
                      question: "Where will your banyan's roots go?", piece: .tree),
            Discovery(id: "mango", name: "mango tree", picture: "🥭", kind: .plant,
                      fact: "The mango is India's national fruit. India grows more mangoes than any other country in the world.",
                      question: "How many mangoes will your tree have?"),
            Discovery(id: "tiranga", name: "Tiranga", picture: "🇮🇳", kind: .decor,
                      fact: "India's flag has saffron, white and green stripes, with a blue wheel in the middle.",
                      question: "Where will you fly your flag?", piece: .flag),
            Discovery(id: "chakra", name: "Ashoka Chakra", picture: "☸️", kind: .decor,
                      fact: "The blue wheel in the middle of the flag is the Ashoka Chakra. It has 24 spokes.",
                      question: "What will your wheel look like?", piece: .wheel),
            Discovery(id: "constitution", name: "Constitution book", picture: "📜", kind: .decor,
                      fact: "India's Constitution, its big book of rules, was written beautifully by hand, letter by letter.",
                      question: "What would you write in your book?"),
            Discovery(id: "float", name: "parade float", picture: "🎪", kind: .decor,
                      fact: "At the Republic Day parade in New Delhi, every state shows off a decorated float.",
                      question: "What will your float show?"),
        ])

    static let christmas = ThemeDiscovery(
        title: "Things of Christmas",
        allDone: "You discovered all of Christmas! 🎉",
        things: [
            Discovery(id: "starfish", name: "starfish", picture: "⭐", kind: .fish,
                      fact: "A real starfish has no brain! And if it loses an arm, it can grow a new one.",
                      question: "How many arms will your starfish have?", piece: .star),
            Discovery(id: "comb-jelly", name: "comb jelly", picture: "🪼", kind: .fish,
                      fact: "Comb jellies shimmer with tiny rainbow lights as they swim, like fairy lights in the sea.",
                      question: "What colours will your comb jelly shine?"),
            Discovery(id: "christmas-tree", name: "Christmas tree", picture: "🎄", kind: .plant,
                      fact: "At Christmas, people decorate a tree with lights, bells and a star on top.",
                      question: "What will you hang on your tree?", piece: .tree),
            Discovery(id: "poinsettia", name: "poinsettia", picture: "🌺", kind: .plant,
                      fact: "The poinsettia's red \"petals\" are really leaves. People call it the Christmas flower.",
                      question: "What colour will your poinsettia be?", piece: .flower),
            Discovery(id: "paper-star", name: "paper star lantern", picture: "🌟", kind: .decor,
                      fact: "In Kerala and across India, many homes hang a big glowing paper star at Christmas.",
                      question: "What pattern will your star have?", piece: .star),
            Discovery(id: "bell", name: "Christmas bell", picture: "🔔", kind: .decor,
                      fact: "Bells ring out at Christmas to share the happy news.",
                      question: "What sound will your bell make?", piece: .bell),
            Discovery(id: "gift", name: "gift box", picture: "🎁", kind: .decor,
                      fact: "Christmas is a time for giving gifts to friends and neighbours.",
                      question: "Who is your gift for?", piece: .gift),
            Discovery(id: "plum-cake", name: "plum cake", picture: "🍰", kind: .decor,
                      fact: "In India, families share rich plum cake full of dried fruit at Christmas.",
                      question: "What's inside your cake?"),
            Discovery(id: "candle", name: "candle", picture: "🕯️", kind: .decor,
                      fact: "Candles are lit at Christmas to bring warm light on the long winter nights.",
                      question: "What will your candle light up?", piece: .candle),
        ])
}

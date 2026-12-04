import Foundation

/// The story of AquaKind, in parts, to read any time in My story.
struct StoryChapter: Identifiable {
    struct Page {
        let text: String
        /// The big picture for the page, made of emoji.
        let art: String
        let scene: Scene
        /// Show the child's own fish on this page.
        var showFish = false
    }

    enum Scene {
        /// `tank` is the child's real tank (their sand, plants and decorations).
        case stormyNight, puddle, tank, sunnyRiver, reef, night
    }

    let number: Int
    let title: String
    let pages: [Page]
    /// What the child is working towards next.
    let goal: String

    var id: Int { number }

    /// One quest: help Bubbles find his Mumma, then thank everyone at the Big
    /// Fish Festival. Each part is a step of that quest.
    /// Concept: docs/AquaKind_Story_Concept.pdf
    static let all: [StoryChapter] = [
        StoryChapter(number: 1, title: "The Big Rain", pages: [
            Page(text: "One night, a huge storm came to the river. Thunder! Lightning! Splash!", art: "⛈️🌊", scene: .stormyNight),
            Page(text: "The rushing water swept little Bubbles away from his river… and away from his Mumma.", art: "🌊🐟💨", scene: .stormyNight),
            Page(text: "In the morning he was alone in a puddle. The rain had washed all his colours away.", art: "💧🫧", scene: .puddle),
            Page(text: "Then YOU found him! You built him a home and painted his colours back.", art: "🫶🐠", scene: .tank, showFish: true),
            Page(text: "\"Mumma always called my name,\" says Bubbles. \"Will you call me too?\" Tap the mic and say his name!", art: "🎤🐟", scene: .tank, showFish: true),
        ], goal: "3 Good Days, so Bubbles trusts you"),

        StoryChapter(number: 2, title: "A Friend for Bubbles", pages: [
            Page(text: "Bubbles loves his new home. But at night he looks at the dark water and whispers, \"Mumma… where are you?\"", art: "🌙🐟💭", scene: .tank, showFish: true),
            Page(text: "Your bowl grew into a small tank. Make Bubbles a friend in Aqua Art, so he's never alone.", art: "🎨🐠✨", scene: .tank, showFish: true),
            Page(text: "Together they want to search the ocean for Mumma. Take them on an ocean walk!", art: "🌊🔍", scene: .reef, showFish: true),
            Page(text: "Out there lives Grandma Turtle. She has lost 3 pearls. Maybe she knows something…", art: "🐢🦪", scene: .reef),
        ], goal: "10 Good Days… a letter is on its way"),

        StoryChapter(number: 3, title: "A Letter in a Bubble", pages: [
            Page(text: "\"Thank you for my pearls!\" says Grandma Turtle. \"I saw a fish with Bubbles' stripes near the Coral Colony.\"", art: "🐢💛", scene: .reef),
            Page(text: "At the colony's Fish Post, a letter is waiting… from MUMMA! She is safe, but the river is muddy after the storm.", art: "💌🐟", scene: .reef),
            Page(text: "\"I'll come when the water is clean,\" she writes. Blow into the mic to send her a bubble reply!", art: "🫧💬", scene: .tank, showFish: true),
            Page(text: "The colony fish send a gift: a Fish Castle for your tank, with a room ready for Mumma.", art: "🏰🛏️", scene: .tank, showFish: true),
        ], goal: "20 Good Days… keep the water clean for Mumma"),

        StoryChapter(number: 4, title: "Mumma Comes Home", pages: [
            Page(text: "Your clean water reached the river. Mumma followed the pipes, all the way to you…", art: "💧➡️🐟", scene: .sunnyRiver),
            Page(text: "Whoosh! Mumma swims into your tank! Bubbles has never been so happy. What a hug!", art: "🐟🤗🐠", scene: .tank, showFish: true),
            Page(text: "Mumma's room in the castle is hers now, and the castle kitchen opens: Mumma cooks!", art: "🏰🍳", scene: .tank, showFish: true),
            Page(text: "Feed the whole family, and take a family photo for your Scrapbook!", art: "📸💛", scene: .tank, showFish: true),
        ], goal: "35 Good Days… a thank-you party"),

        StoryChapter(number: 5, title: "Home to the River", pages: [
            Page(text: "Bubbles and Mumma want to thank all the river fish who helped them. Let's have a party!", art: "🏞️🎉", scene: .sunnyRiver),
            Page(text: "The DJ Party is open. Make a beat and your fish will dance!", art: "🎧🕺🐟", scene: .tank, showFish: true),
            Page(text: "A bubble stone arrived for party bubbles. Teach your fish a trick to show at the party!", art: "🫧🎈", scene: .tank, showFish: true),
        ], goal: "50 Good Days… Grandma Turtle has a surprise"),

        StoryChapter(number: 6, title: "Grandma Turtle's Map", pages: [
            Page(text: "Grandma Turtle never forgot your kindness. She gives you her old map!", art: "🐢🗺️", scene: .reef),
            Page(text: "Follow it on your ocean walk. Find the old coin and the treasure is yours!", art: "🪙🔍", scene: .reef, showFish: true),
            Page(text: "Inside: shiny pebbles, one for every fish. \"The best treasure is sharing,\" says Mumma.", art: "🧰💎", scene: .tank, showFish: true),
        ], goal: "70 Good Days… something glows at night"),

        StoryChapter(number: 7, title: "Lights in the Night", pages: [
            Page(text: "One night, Jelly from the ocean visits with her glowing friends.", art: "🌙🪼✨", scene: .night),
            Page(text: "Mumma sings the river lullaby. Fish need a dark, quiet night to sleep, just like you.", art: "🎶😴", scene: .night, showFish: true),
            Page(text: "Now your tank glows at bedtime: the night garden! Visit at bedtime and say goodnight.", art: "🪔🌿✨", scene: .night, showFish: true),
        ], goal: "100 Good Days… the Big Fish Festival"),

        StoryChapter(number: 8, title: "The Big Fish Festival", pages: [
            Page(text: "Everyone is coming: Grandma Turtle, Jelly, the colony fish and all the river fish!", art: "🐢🪼🐟🐠", scene: .sunnyRiver),
            Page(text: "In the castle ballroom, your fish dance to YOUR beat and show their best tricks.", art: "🪩💃🐟", scene: .tank, showFish: true),
            Page(text: "The river elder calls your name: \"For 100 days of care, the Golden Fin!\"", art: "🏅🐟", scene: .sunnyRiver),
            Page(text: "Bubbles and Mumma hug you through the glass. \"Home is wherever you are.\"", art: "💛🫧", scene: .tank, showFish: true),
        ], goal: "Keep looking after your fish, every day"),
    ]

    static func chapter(_ n: Int) -> StoryChapter? { all.first { $0.number == n } }
}

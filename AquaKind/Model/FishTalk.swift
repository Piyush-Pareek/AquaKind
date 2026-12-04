import Foundation

/// What fish say, in their own personality's voice: to the child, and to
/// each other. Short lines a 7-year-old can read.
enum FishTalk {
    /// When the child gives a gentle tap.
    static func petted(_ p: Personality) -> String {
        switch p {
        case .curious: ["Ooh, what's that?", "Hello again!", "Tickles!"].randomElement()!
        case .playful: ["Again! Again!", "Wheee!", "Tag, you're it!"].randomElement()!
        case .bossy: ["Hmm. Fine.", "I'm busy, you know.", "OK, one tap."].randomElement()!
        case .shy: ["Oh! Hi…", "Um… hello.", "*blushes*"].randomElement()!
        case .sleepy: ["Mm… five more minutes.", "Yaaawn…", "Zzz… huh?"].randomElement()!
        }
    }

    /// Too many taps for a fish that doesn't like them.
    static func grumpy(_ p: Personality) -> String {
        switch p {
        case .sleepy: ["Hmph! Let me sleep!", "Too much! I'm going to bed.", "Grr… I was dreaming!"].randomElement()!
        case .shy: ["Too much! I'm hiding.", "Please… gently!", "Eek! Bye!"].randomElement()!
        case .bossy: ["Enough! I'm the boss here!", "Stop poking me!", "Hmph!"].randomElement()!
        default: "Hmph!"
        }
    }

    /// Lots of loud taps on the glass.
    static let tooLoud = ["Too loud! Gentle taps, please.", "Ouch, my ears!", "The glass is shaking!"]

    /// The whole tank shook.
    static let earthquake = ["Whoa! Earthquake!", "Everything is shaking!", "Hold on to the plants!"]

    static func called(_ name: String) -> String {
        ["Did you call me?", "Here I am!", "Yes? I'm \(name)!", "Coming!"].randomElement()!
    }

    static func trickRefused(hungry: Bool, sleeping: Bool) -> String {
        if sleeping { return "Zzz… tricks tomorrow." }
        if hungry { return "Too hungry for tricks…" }
        return "Not now!"
    }

    static let yum = ["Yum!", "Tasty!", "Mmm, flakes!", "More please!", "Crunch!"]
    static let full = ["I'm full!", "No more, thanks!", "Too much food…"]
    static let night = ["Zzz…", "Shh… we're sleeping.", "Good night!"]

    /// A little chat between two fish who meet. Two lines each, taking turns.
    static func chat(_ a: (name: String, p: Personality), _ b: (name: String, p: Personality),
                     plants: Bool, castle: Bool) -> [(speaker: Int, text: String)] {
        var options: [[(Int, String)]] = [
            [(0, "Hi \(b.name)!"), (1, "Hi \(a.name)! Nice fins."), (0, "Thanks! Coloured by our friend."), (1, "Mine too!")],
            [(0, "Did you eat breakfast?"), (1, "Yes! One shake each."), (0, "That's the rule!")],
            [(0, "Is the water clean today?"), (1, "Sparkly! Our friend wiped the glass.")],
            [(0, "Want to race?"), (1, "To the plants and back!"), (0, "Go!")],
        ]
        if plants { options.append([(0, "Let's hide in the plants!"), (1, "Shh, nobody will find us.")]) }
        if castle { options.append([(0, "Have you seen the castle?"), (1, "I napped in it! So cosy.")]) }
        switch (a.p, b.p) {
        case (.sleepy, _), (_, .sleepy):
            options.append([(0, "Yaaawn…"), (1, "Are you sleepy again?"), (0, "Always.")])
        case (.bossy, _):
            options.append([(0, "Follow me, \(b.name)!"), (1, "Why do you always go first?"), (0, "Because I'm the boss!")])
        case (.shy, _):
            options.append([(0, "Um… hi."), (1, "Don't be shy! Swim with me.")])
        case (.playful, .playful):
            options.append([(0, "Tag! You're it!"), (1, "Not fair, I wasn't ready!")])
        default:
            options.append([(0, "What's that sparkly thing?"), (1, "A pearl? Let's look!")])
        }
        return options.randomElement()!.map { (speaker: $0.0, text: $0.1) }
    }
}

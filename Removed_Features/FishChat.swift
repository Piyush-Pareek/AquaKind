import Foundation

/// Something the child says (or gives) to all the fish at once. The fish
/// gather round and talk about it together, each in its own voice.
enum ChatTopic: String, CaseIterable, Identifiable {
    case food, joke, day, gift, helped, dream, scared, play
    var id: String { rawValue }

    /// What the child says.
    var prompt: String {
        switch self {
        case .food: "What's your favourite food?"
        case .joke: "Tell me a joke!"
        case .day: "How was your day?"
        case .gift: "I brought you a shiny pebble!"
        case .helped: "I helped at home today!"
        case .dream: "What do you dream about?"
        case .scared: "What scares you?"
        case .play: "What shall we play?"
        }
    }

    var emoji: String {
        switch self {
        case .food: "🍤"
        case .joke: "😂"
        case .day: "☀️"
        case .gift: "🎁"
        case .helped: "🏠"
        case .dream: "💤"
        case .scared: "👻"
        case .play: "🎈"
        }
    }

    var button: String {
        switch self {
        case .food: "Favourite food?"
        case .joke: "Tell a joke"
        case .day: "How was your day?"
        case .gift: "Give a pebble"
        case .helped: "I helped at home!"
        case .dream: "Dreams?"
        case .scared: "What scares you?"
        case .play: "Let's play!"
        }
    }
}

/// One line in a group chat.
struct ChatLine: Equatable {
    let fishID: Fish.ID
    let text: String
}

enum FishChat {
    /// A little discussion: the keenest fish answer first, shy ones last,
    /// and a couple of friends react to each other at the end.
    static func discussion(_ topic: ChatTopic, fishes: [Fish]) -> [ChatLine] {
        let order: [Personality] = [.playful, .curious, .bossy, .sleepy, .shy]
        let speakers = Array(fishes.sorted {
            (order.firstIndex(of: $0.traits) ?? 0) < (order.firstIndex(of: $1.traits) ?? 0)
        }.prefix(5))
        guard !speakers.isEmpty else { return [] }

        var lines = speakers.map { ChatLine(fishID: $0.id, text: answer(topic, $0.traits, name: $0.name)) }

        // Friends react to each other, like a real conversation.
        if speakers.count >= 2 {
            let first = speakers[0], second = speakers[1]
            lines.append(ChatLine(fishID: second.id, text: reaction(topic, to: first.name, second.traits)))
        }
        if speakers.count >= 3, let last = speakers.last {
            lines.append(ChatLine(fishID: speakers[0].id, text: "\(last.name), you're so funny!"))
        }
        return lines
    }

    private static func answer(_ topic: ChatTopic, _ p: Personality, name: String) -> String {
        let bank: [Personality: [String]]
        switch topic {
        case .food:
            bank = [.playful: ["Flakes! Crunchy, zoomy flakes!", "Anything I can chase!"],
                    .curious: ["I want to try ALL the foods.", "What does a mango taste like?"],
                    .bossy: ["The biggest flake. Always mine.", "Flakes. And I eat first!"],
                    .sleepy: ["Mmm… flakes… then a nap.", "Whatever's on the sand… yawn."],
                    .shy: ["Um… the little flakes.", "I like whatever's left… it's okay."]]
        case .joke:
            bank = [.playful: ["Why are fish so clever? They live in schools!", "What do fish sing? Scales!"],
                    .curious: ["Why don't fish play tennis? They're scared of the net!", "Which fish is a doctor? A sturgeon!"],
                    .bossy: ["I'm the joke boss. Knock knock! … Fish don't have doors.", "The best joke is me winning. Ha!"],
                    .sleepy: ["Why was the fish tired? It swam all day… like me. Zzz.", "Joke… later… sleeping."],
                    .shy: ["Um… what do you call a fish with no eyes? A fsh!", "I know one… never mind… okay! Fishsticks!"]]
        case .day:
            bank = [.playful: ["I did 100 loops round the plants!", "Super fun! I raced everyone!"],
                    .curious: ["I found a new pebble behind the rock!", "I watched a bubble go all the way up!"],
                    .bossy: ["Great. I kept everyone in line.", "I swam first everywhere. As usual."],
                    .sleepy: ["I had three naps. Best day ever.", "Sleepy… cosy… perfect."],
                    .shy: ["Quiet… I hid by the plants. It was nice.", "Good… now you're here, it's better."]]
        case .gift:
            bank = [.playful: ["Ooh! Can I push it around?", "Shiny! Let's play pebble-ball!"],
                    .curious: ["Where did it come from? Is it from the sea?", "Let me look at every side of it!"],
                    .bossy: ["I'll keep it safe. It's mine now.", "A pebble for the king! Thank you."],
                    .sleepy: ["It's a good pillow… thank you.", "Shiny… warm… zzz."],
                    .shy: ["For us? Oh… thank you so much.", "It's the prettiest pebble ever."]]
        case .helped:
            bank = [.playful: ["Yay! You're a super helper!", "High fin! You did it!"],
                    .curious: ["What did you do? Tell us everything!", "Helping at home is like cleaning our tank!"],
                    .bossy: ["Good job. A real team captain.", "That's how a leader does it!"],
                    .sleepy: ["So proud… I'll dream about it.", "You worked hard… now rest, like me."],
                    .shy: ["That's really kind of you.", "You're the best friend we have."]]
        case .dream:
            bank = [.playful: ["Racing a dolphin! I won!", "A giant bouncy bubble castle!"],
                    .curious: ["Exploring the whole ocean!", "Finding where all the bubbles go."],
                    .bossy: ["Being king of the reef.", "A tank twice as big. All mine."],
                    .sleepy: ["Dreaming about… sleeping more.", "A soft clam bed… zzz."],
                    .shy: ["Swimming with you, outside the glass.", "A quiet cave full of friends."]]
        case .scared:
            bank = [.playful: ["Nothing! Okay… maybe loud knocking.", "Being bored! That's scary!"],
                    .curious: ["Things I don't know yet… but I still look!", "The dark corner. But I peeked once!"],
                    .bossy: ["Me? Scared? Never. … Maybe the net.", "Nothing scares the boss."],
                    .sleepy: ["Being woken up. Very scary.", "No more naps. Eek."],
                    .shy: ["Loud noises… and big shadows.", "Being alone. But you're here."]]
        case .play:
            bank = [.playful: ["Tag! You're it!", "Bubble chase! Blow us some bubbles!"],
                    .curious: ["Hide and seek in the plants!", "Let's find the shiniest pebble!"],
                    .bossy: ["Follow the leader. I'm the leader.", "A race. I'll win."],
                    .sleepy: ["Who can stay still longest? I'm good at that.", "Sleeping game… zzz."],
                    .shy: ["Can I just watch? It's fun to watch.", "Something quiet, maybe?"]]
        }
        return bank[p]?.randomElement() ?? "Hmm!"
    }

    private static func reaction(_ topic: ChatTopic, to name: String, _ p: Personality) -> String {
        switch p {
        case .playful: ["Haha, good one \(name)!", "Me too, me too!", "Race you to it, \(name)!"].randomElement()!
        case .curious: ["Really, \(name)? Tell me more!", "I never thought of that!"].randomElement()!
        case .bossy: ["I said it better, \(name).", "Fine, \(name). Good answer."].randomElement()!
        case .sleepy: ["Mmm… yes… what \(name) said.", "Zzz… huh? Yes!"].randomElement()!
        case .shy: ["I… I agree with \(name).", "That was nice, \(name)."].randomElement()!
        }
    }
}

// MARK: - Talking about the child's real home jobs (the heart of AquaKind)

extension FishChat {
    /// Bubbles first, then the others (keen ones before shy ones).
    private static func crew(_ game: GameState) -> [Fish] {
        let order: [Personality] = [.playful, .curious, .bossy, .sleepy, .shy]
        let others = game.fishInTank.filter { $0.kind != .bubbles }.sorted {
            (order.firstIndex(of: $0.traits) ?? 0) < (order.firstIndex(of: $1.traits) ?? 0)
        }
        return Array(([game.bubbles].compactMap { $0 } + others).prefix(4))
    }

    private static func greeting(_ now: Date) -> String {
        let h = Calendar.current.component(.hour, from: now)
        return h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening"
    }

    /// The fish talk through today's home jobs with the child: what the job
    /// is, the matching job they'll do in the tank, how it went, streaks.
    static func jobTalk(_ game: GameState, now: Date = .now) -> [ChatLine] {
        let fish = crew(game)
        guard let lead = fish.first else { return [] }
        let name = game.childName.isEmpty ? "friend" : game.childName
        let today = game.today(now: now)
        let tasks = game.data.homeTasks
        var lines: [ChatLine] = []
        func say(_ i: Int, _ text: String) {
            guard i < fish.count else { return }
            lines.append(ChatLine(fishID: fish[i].id, text: text))
        }

        if tasks.isEmpty {
            say(0, "\(name), you don't have a home job yet! Ask a grown-up to pick one in the Parent corner.")
            say(1, "Then we can do our jobs at the same time!")
            return lines
        }
        let pending = tasks.filter { !today.tasksDone.contains($0.id) }
        let streak = game.jobStreak(now: now)
        if let job = pending.first {
            let chore = FishChore.matching(job.title)
            say(0, "\(greeting(now)), \(name)! Today's home job: \(job.emoji) \(job.title).")
            say(1, "And I'll \(chore.fishJob.lowercased()) at the same time! Race you! 🏁")
            say(2, "Ooh, how do you \(job.title.lowercased())? Tell us when you're done!")
            if fish.count > 3 { say(3, "You can do it… I believe in you. 💛") }
            say(0, streak > 1 ? "That's \(streak) days in a row of helping. Wow!"
                              : "Tap the job on the yellow note when it's done, or tap \"Do it with \(lead.name)\".")
            if pending.count > 1 { say(1, "And after that: \(pending[1].emoji) \(pending[1].title)!") }
        } else if !tasks.allSatisfy({ today.tasksConfirmed.contains($0.id) }) {
            say(0, "You did all your home jobs today, \(name)! 🎉 A grown-up will check.")
            say(1, "Best helper in the whole ocean!")
            if today.jobFeelings.values.contains("tricky") {
                say(2, "You said one was tricky, but you did it anyway. That's brave!")
            }
        } else {
            say(0, "A grown-up checked all your jobs. You're a real helper, \(name)! ⭐️")
            say(1, "Same time tomorrow? I'll be ready!")
            if streak > 1 { say(2, "\(streak) days in a row! Our whole tank is proud.") }
        }
        return lines
    }

    /// Right after the child says a job is done (and how it went).
    static func jobDone(_ game: GameState, task: HomeTask, feeling: String) -> [ChatLine] {
        let fish = crew(game)
        guard !fish.isEmpty else { return [] }
        let name = game.childName.isEmpty ? "friend" : game.childName
        let chore = FishChore.matching(task.title)
        var lines: [ChatLine] = []
        func say(_ i: Int, _ text: String) {
            guard i < fish.count else { return }
            lines.append(ChatLine(fishID: fish[i].id, text: text))
        }
        switch feeling {
        case "easy": say(0, "Easy peasy! You did \(task.title.lowercased()) so fast, \(name)!")
        case "tricky": say(0, "Tricky, but you did it! Next time it'll be easier. 💪")
        default: say(0, "Fun jobs are the best jobs! 🎉 Thank you, \(name)!")
        }
        say(1, "And I finished my job too: \(chore.emoji) \(chore.fishJob.lowercased())!")
        say(2, "Hooray for \(name)! 👏")
        say(0, "Here's \(GameRules.jobTickReward) stars for you! When a grown-up checks it, you get \(GameRules.jobApprovedReward) more! 🦪")
        return lines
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

import AppIntents
import Foundation

// Siri and Shortcuts. The child (or a parent) can say:
//   "How is my fish in AquaKind?"
//   "I did my home job in AquaKind"   (Siri asks which one)
//   "What's my home job in AquaKind?"
//   "Feed my fish in AquaKind"        (opens the tank)
// They work without setting anything up: they appear in the Shortcuts app
// automatically. Ticking a job here still needs a grown-up to check it.

@MainActor
private func liveGame() -> GameState {
    if let game = GameState.live { return game }
    let game = GameState()
    GameState.live = game
    return game
}

struct CheckOnFishIntent: AppIntent {
    static let title: LocalizedStringResource = "Check on my fish"
    static let description = IntentDescription("Hear how your fish is and what it would like to do.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let game = liveGame()
        game.startDay()
        let snap = WidgetBridge.snapshot(game)
        let mood = snap.mood(at: .now)
        let days = snap.goodDays == 1 ? "1 Good Day" : "\(snap.goodDays) Good Days"
        return .result(dialog: "\(snap.fishName) says: \(mood.line) You have \(days) together.")
    }
}

struct WhatsMyJobIntent: AppIntent {
    static let title: LocalizedStringResource = "What's my home job?"
    static let description = IntentDescription("Hear today's home jobs.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let game = liveGame()
        let today = game.today()
        let left = game.activeJobs.filter { !today.tasksDone.contains($0.id) }
        let fish = game.bubbles?.name ?? "Bubbles"
        if !game.data.parentMode {
            return .result(dialog: "\(fish) says: No jobs today, just fun! Come and play with me in the tank.")
        }
        if game.activeJobs.isEmpty {
            return .result(dialog: "There are no home jobs yet. A grown-up can add one in the Parent corner.")
        }
        if left.isEmpty {
            return .result(dialog: "You've done all your home jobs today! \(fish) is so proud of you.")
        }
        let list = left.map { $0.title.lowercased() }.joined(separator: ", and ")
        return .result(dialog: "Today's home job: \(list). \(fish) will do a tank job at the same time!")
    }
}

struct DidHomeJobIntent: AppIntent {
    static let title: LocalizedStringResource = "I did my home job"
    static let description = IntentDescription("Tell your fish you finished a home job. A grown-up will check it.")

    @Parameter(title: "Home job", requestValueDialog: "Which home job did you do?")
    var job: HomeJobEntity

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let game = liveGame()
        let fish = game.bubbles?.name ?? "Bubbles"
        guard game.activeJobs.contains(where: { $0.id == job.id }) else {
            return .result(dialog: "I couldn't find that home job.")
        }
        let paid = game.childDidTask(job.id)
        let reward = paid > 0 ? " Here's \(paid) Moti!" : ""
        return .result(dialog: "\(fish) says: Yay, well done!\(reward) When a grown-up checks it, you get \(GameRules.jobApprovedReward) more.")
    }
}

struct OpenTankIntent: AppIntent {
    static let title: LocalizedStringResource = "Open my tank"
    static let description = IntentDescription("Open AquaKind to feed and look after your fish.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        .result()
    }
}

/// A home job a grown-up set, for Siri to pick from.
struct HomeJobEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Home job"
    static let defaultQuery = HomeJobQuery()

    var id: UUID
    var title: String
    var emoji: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(emoji) \(title)")
    }
}

struct HomeJobQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [HomeJobEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [HomeJobEntity] {
        let today = liveGame().today()
        return all().filter { !today.tasksDone.contains($0.id) }
    }

    @MainActor
    private func all() -> [HomeJobEntity] {
        liveGame().activeJobs.map { HomeJobEntity(id: $0.id, title: $0.title, emoji: $0.emoji) }
    }
}

struct AquaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CheckOnFishIntent(), phrases: [
            "How is my fish in \(.applicationName)",
            "Check on my fish in \(.applicationName)",
            "How's my fish in \(.applicationName)",
        ], shortTitle: "How is my fish?", systemImageName: "fish.fill")
        AppShortcut(intent: DidHomeJobIntent(), phrases: [
            "I did my home job in \(.applicationName)",
            "Tell \(.applicationName) I did my job",
            "I finished my chore in \(.applicationName)",
        ], shortTitle: "I did my home job", systemImageName: "checkmark.circle.fill")
        AppShortcut(intent: WhatsMyJobIntent(), phrases: [
            "What's my home job in \(.applicationName)",
            "What is my job today in \(.applicationName)",
        ], shortTitle: "Today's home job", systemImageName: "house.fill")
        AppShortcut(intent: OpenTankIntent(), phrases: [
            "Feed my fish in \(.applicationName)",
            "Open my tank in \(.applicationName)",
        ], shortTitle: "Open my tank", systemImageName: "drop.fill")
    }
}

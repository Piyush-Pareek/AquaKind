import SwiftUI
import WidgetKit

/// Keeps the Home Screen widget up to date: after the game saves, it writes a
/// small snapshot (and a picture of the fish when it changes) into the App
/// Group folder and asks the widget to refresh. Quietly does nothing if the
/// App Group isn't set up yet.
enum WidgetBridge {
    private static var pending: Task<Void, Never>?
    private static var lastFish: Data?

    /// Called after every save; waits a moment so quick taps make one update.
    static func schedule(_ game: GameState) {
        pending?.cancel()
        pending = Task { @MainActor [weak game] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let game else { return }
            publish(game)
        }
    }

    static func publish(_ game: GameState, now: Date = .now) {
        guard AquaShared.container != nil else { return }
        snapshot(game, now: now).save()
        if let fish = game.bubbles ?? game.data.fish.first {
            let signature = try? JSONEncoder().encode(fish)
            if signature != lastFish, let url = AquaShared.fishImageURL {
                let renderer = ImageRenderer(content: FishPortrait(fish: fish, width: 320).padding(10))
                renderer.scale = 2
                if let png = renderer.uiImage?.pngData() {
                    try? png.write(to: url, options: .atomic)
                    lastFish = signature
                }
            }
        }
        WidgetCenter.shared.reloadTimelines(ofKind: AquaShared.widgetKind)
    }

    static func snapshot(_ game: GameState, now: Date = .now) -> WidgetSnapshot {
        let today = game.today(now: now)
        let jobs = game.activeJobs.map {
            WidgetSnapshot.Job(emoji: $0.emoji, title: $0.title, done: today.tasksDone.contains($0.id), checked: today.tasksConfirmed.contains($0.id))
        }
        return WidgetSnapshot(childName: game.childName.isEmpty ? "friend" : game.childName,
                              fishName: game.bubbles?.name ?? "Bubbles",
                              goodDays: game.data.goodDays,
                              chapter: game.chapter,
                              nextChapterAt: GameRules.nextChapterTarget(goodDays: game.data.goodDays),
                              streak: game.data.streak,
                              lastFed: game.data.lastFed,
                              bedtime: game.data.bedtime,
                              day: today.day,
                              breakfastDone: today.done.contains(.breakfast),
                              dinnerDone: today.done.contains(.dinner),
                              missionsDone: today.done.count,
                              jobs: jobs,
                              parentMode: game.data.parentMode,
                              updated: now)
    }
}

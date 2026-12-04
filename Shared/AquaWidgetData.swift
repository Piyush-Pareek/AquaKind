import Foundation

// Shared by the app AND the widget extension (tick both targets for this file
// in Xcode's File inspector). The app writes a small snapshot of the fish into
// the App Group folder; the widget reads it. Nothing leaves the iPad.

nonisolated enum AquaShared {
    /// Must match the App Group added to BOTH targets (Signing & Capabilities).
    static let appGroup = "group.in.geu.iosdc.AquaKind"
    static let widgetKind = "AquaKindFish"

    static var container: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) }
    static var snapshotURL: URL? { container?.appending(path: "widget-snapshot.json") }
    static var fishImageURL: URL? { container?.appending(path: "widget-fish.png") }
}

/// What the widget (and Siri) need to know about the fish today.
nonisolated struct WidgetSnapshot: Codable, Equatable {
    struct Job: Codable, Equatable, Hashable {
        var emoji: String
        var title: String
        var done: Bool
        var checked: Bool
    }

    var childName: String
    var fishName: String
    var goodDays: Int
    var chapter: Int
    /// Good Days needed for the next chapter (nil after the last one).
    var nextChapterAt: Int?
    var streak: Int
    var lastFed: Date?
    /// Minutes after midnight.
    var bedtime: Int
    /// The day the meal and job ticks below are for.
    var day: Date
    var breakfastDone: Bool
    var dinnerDone: Bool
    var missionsDone: Int
    var jobs: [Job]
    /// Parent mode on: show home jobs. Off (or an older snapshot): show meals.
    var parentMode: Bool? = nil
    var updated: Date

    static func load() -> WidgetSnapshot? {
        guard let url = AquaShared.snapshotURL, let bytes = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: bytes)
    }

    func save() {
        guard let url = AquaShared.snapshotURL, let bytes = try? JSONEncoder().encode(self) else { return }
        try? bytes.write(to: url, options: .atomic)
    }

    static let preview = WidgetSnapshot(childName: "Aarav", fishName: "Bubbles", goodDays: 7, chapter: 2, nextChapterAt: 10, streak: 3,
                                        lastFed: .now, bedtime: 21 * 60 + 30, day: .now, breakfastDone: true, dinnerDone: false,
                                        missionsDone: 3, jobs: [Job(emoji: "🪴", title: "Water the plants", done: false, checked: false)],
                                        updated: .now)

    /// The jobs and meals only count if they are for today.
    func isToday(_ now: Date) -> Bool { Calendar.current.isDate(day, inSameDayAs: now) }

    func jobsToday(_ now: Date) -> [Job] {
        isToday(now) ? jobs : jobs.map { Job(emoji: $0.emoji, title: $0.title, done: false, checked: false) }
    }

    /// What the fish would say right now, with a face to match.
    func mood(at now: Date) -> (emoji: String, line: String) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let minute = (c.hour ?? 12) * 60 + (c.minute ?? 0)
        let today = isToday(now)
        if minute >= bedtime || minute < 6 * 60 {
            return ("😴", "Shh… I'm asleep. Goodnight, \(childName)!")
        }
        if minute < 12 * 60 && !(today && breakfastDone) {
            return ("🍽️", "Good morning, \(childName)! Breakfast time?")
        }
        if minute >= max(17 * 60, bedtime - 150) && !(today && dinnerDone) {
            return ("🍽️", "My tummy is rumbling… dinner time?")
        }
        if let job = jobsToday(now).first(where: { !$0.done }) {
            return ("🫧", "Shall we do it together? \(job.emoji) \(job.title)")
        }
        return ("💛", "I'm happy! Thanks for looking after me.")
    }
}

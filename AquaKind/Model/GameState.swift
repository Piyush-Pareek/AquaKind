import Foundation
import Observation

/// Everything that gets saved on the iPad. Nothing leaves the device.
struct SaveData: Codable, Equatable {
    enum Onboarding: String, Codable {
        case name, done
    }

    var onboarding: Onboarding = .name
    var childName = ""
    var startDate = Date.now
    var fish: [Fish] = [.newBubbles()]

    var moti = 0
    var taare = 0
    var streak = 0
    var shields = 2
    var goodDays = 0

    var lastFed: Date?
    var lastCleaned: Date?

    /// Water taps counted today for the Play mission.
    var playTaps = 0
    var playDay: Date?
    var playRewardPaid = false

    var paintRewardPaid = false
}

extension SaveData {
    /// Reads a save, using the default for any field an older save doesn't have,
    /// so adding a new field never wipes a child's progress.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SaveData()
        onboarding = try c.decodeIfPresent(Onboarding.self, forKey: .onboarding) ?? d.onboarding
        childName = try c.decodeIfPresent(String.self, forKey: .childName) ?? d.childName
        startDate = try c.decodeIfPresent(Date.self, forKey: .startDate) ?? d.startDate
        fish = try c.decodeIfPresent([Fish].self, forKey: .fish) ?? d.fish
        moti = try c.decodeIfPresent(Int.self, forKey: .moti) ?? d.moti
        taare = try c.decodeIfPresent(Int.self, forKey: .taare) ?? d.taare
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? d.streak
        shields = try c.decodeIfPresent(Int.self, forKey: .shields) ?? d.shields
        goodDays = try c.decodeIfPresent(Int.self, forKey: .goodDays) ?? d.goodDays
        lastFed = try c.decodeIfPresent(Date.self, forKey: .lastFed)
        lastCleaned = try c.decodeIfPresent(Date.self, forKey: .lastCleaned)
        playTaps = try c.decodeIfPresent(Int.self, forKey: .playTaps) ?? d.playTaps
        playDay = try c.decodeIfPresent(Date.self, forKey: .playDay)
        playRewardPaid = try c.decodeIfPresent(Bool.self, forKey: .playRewardPaid) ?? d.playRewardPaid
        paintRewardPaid = try c.decodeIfPresent(Bool.self, forKey: .paintRewardPaid) ?? d.paintRewardPaid
    }
}

/// The single source of truth the screens read and change.
/// Screens call methods here; each method updates `data` and saves it.
@Observable
final class GameState {
    private(set) var data: SaveData
    private let store: SaveStore

    init(store: SaveStore = .onDisk) {
        self.store = store
        self.data = store.load() ?? SaveData()
    }

    // MARK: Reading

    var childName: String { data.childName }
    var bubbles: Fish? { data.fish.first { $0.kind == .bubbles } }
    var chapter: Int { GameRules.chapter(goodDays: data.goodDays) }

    func dayNumber(now: Date = .now) -> Int {
        GameRules.dayNumber(start: data.startDate, now: now)
    }

    func foodLevel(now: Date = .now) -> Double {
        GameRules.foodLevel(lastFed: data.lastFed, now: now)
    }

    func cleanLevel(now: Date = .now) -> Double {
        GameRules.cleanLevel(lastCleaned: data.lastCleaned, now: now)
    }

    func playTapsToday(now: Date = .now) -> Int {
        isSameDay(data.playDay, now) ? data.playTaps : 0
    }

    // MARK: Changing

    /// Saves the child's name. Returns false if the name isn't usable.
    @discardableResult
    func setName(_ raw: String, now: Date = .now) -> Bool {
        guard let name = GameRules.cleanedName(raw) else { return false }
        data.childName = name
        data.startDate = now
        data.onboarding = .done
        save()
        return true
    }

    /// Counts one tap on the water. Returns the Moti earned (0 most of the time).
    @discardableResult
    func registerWaterTap(now: Date = .now) -> Int {
        if !isSameDay(data.playDay, now) {
            data.playDay = now
            data.playTaps = 0
            data.playRewardPaid = false
        }
        data.playTaps += 1
        var earned = 0
        if data.playTaps >= GameRules.playTapsNeeded && !data.playRewardPaid {
            data.playRewardPaid = true
            earned = GameRules.playReward
            data.moti += earned
        }
        save()
        return earned
    }

    /// Saves what the child painted in Aqua Art. Returns the Moti earned:
    /// the first time Bubbles gets his colours back pays a reward.
    @discardableResult
    func paintFish(_ id: Fish.ID, paint: FishPaint, strokes: Data?, outlineDone: Bool = true) -> Int {
        guard let index = data.fish.firstIndex(where: { $0.id == id }) else { return 0 }
        data.fish[index].paint = paint
        data.fish[index].strokes = strokes
        data.fish[index].outlineDone = outlineDone
        var earned = 0
        if !data.paintRewardPaid && !data.fish[index].isBlank {
            data.paintRewardPaid = true
            earned = GameRules.firstPaintReward
            data.moti += earned
        }
        save()
        return earned
    }

    /// Gives a fish a new name. Returns false (and changes nothing) if the
    /// name isn't usable.
    @discardableResult
    func renameFish(_ id: Fish.ID, to raw: String) -> Bool {
        guard let name = GameRules.cleanedName(raw),
              let index = data.fish.firstIndex(where: { $0.id == id }) else { return false }
        data.fish[index].name = name
        save()
        return true
    }

    /// Starts over. Used by the "-resetGame" launch argument while developing.
    func reset() {
        data = SaveData()
        save()
    }

    // MARK: Private

    private func save() { store.save(data) }

    private func isSameDay(_ a: Date?, _ b: Date) -> Bool {
        guard let a else { return false }
        return Calendar.current.isDate(a, inSameDayAs: b)
    }
}

/// Reads and writes `SaveData` as JSON in Application Support.
/// Tests use `.inMemory` so they never touch the real save.
struct SaveStore {
    let load: () -> SaveData?
    let save: (SaveData) -> Void

    static var onDisk: SaveStore {
        let url = URL.applicationSupportDirectory.appending(path: "aquakind-save.json")
        return SaveStore(
            load: {
                guard let bytes = try? Data(contentsOf: url) else { return nil }
                return try? JSONDecoder().decode(SaveData.self, from: bytes)
            },
            save: { data in
                do {
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try JSONEncoder().encode(data).write(to: url, options: .atomic)
                } catch {
                    print("AquaKind: could not save – \(error)")
                }
            }
        )
    }

    static func inMemory(_ initial: SaveData? = nil) -> SaveStore {
        final class Box { var value: SaveData? }
        let box = Box()
        box.value = initial
        return SaveStore(load: { box.value }, save: { box.value = $0 })
    }
}

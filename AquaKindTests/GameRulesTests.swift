import Foundation
import Testing
@testable import AquaKind

@Suite("Name")
struct NameTests {
    @Test func trimsAndCapitalises() {
        #expect(GameRules.cleanedName("  aarav ") == "Aarav")
        #expect(GameRules.cleanedName("meera   devi") == "Meera devi")
    }

    @Test func acceptsHindiNames() {
        #expect(GameRules.cleanedName("आरव") == "आरव")
    }

    @Test(arguments: ["", "   ", "Aarav1", "a@b", "ThisNameIsWayTooLong"])
    func rejectsBadNames(_ raw: String) {
        #expect(GameRules.cleanedName(raw) == nil)
    }
}

@Suite("Days and needs")
struct NeedsTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func firstDayIsDayOne() {
        #expect(GameRules.dayNumber(start: start, now: start) == 1)
        #expect(GameRules.dayNumber(start: start, now: start.addingTimeInterval(86_400 * 11)) == 12)
    }

    @Test func foodTurnsRedAboutSixHoursAfterAMeal() {
        let fed = start
        #expect(GameRules.foodLevel(lastFed: fed, now: fed) == 1)
        #expect(NeedLevel(GameRules.foodLevel(lastFed: fed, now: fed.addingTimeInterval(3 * 3600))) == .good)
        let sixHours = GameRules.foodLevel(lastFed: fed, now: fed.addingTimeInterval(6 * 3600))
        #expect(abs(sixHours - 0.3) < 0.001)
        #expect(NeedLevel(GameRules.foodLevel(lastFed: fed, now: fed.addingTimeInterval(7 * 3600))) == .urgent)
        #expect(GameRules.foodLevel(lastFed: fed, now: fed.addingTimeInterval(48 * 3600)) == 0)
    }

    @Test func ringColoursFollowThePrototype() {
        #expect(NeedLevel(0.9) == .good)
        #expect(NeedLevel(0.59) == .low)
        #expect(NeedLevel(0.29) == .urgent)
    }
}

@Suite("Chapters")
struct ChapterTests {
    @Test func chaptersUnlockWithGoodDays() {
        #expect(GameRules.chapter(goodDays: 0) == 1)
        #expect(GameRules.chapter(goodDays: 3) == 2)
        #expect(GameRules.chapter(goodDays: 9) == 2)
        #expect(GameRules.chapter(goodDays: 10) == 3)
        #expect(GameRules.nextChapterTarget(goodDays: 9) == 10)
        #expect(GameRules.nextChapterTarget(goodDays: 100) == nil)
    }
}

@Suite("Game state")
struct GameStateTests {
    @Test func namingFinishesThisOnboardingStepAndSaves() {
        let store = SaveStore.inMemory()
        let game = GameState(store: store)
        #expect(game.setName("aarav"))
        #expect(game.data.onboarding == .done)
        // A fresh GameState on the same store sees the saved name.
        #expect(GameState(store: store).childName == "Aarav")
    }

    @Test func badNameChangesNothing() {
        let game = GameState(store: .inMemory())
        #expect(!game.setName("123"))
        #expect(game.data.onboarding == .name)
    }

    @Test func playMissionPaysOnceADay() {
        let game = GameState(store: .inMemory())
        let morning = Date(timeIntervalSince1970: 1_800_000_000)
        var earned = 0
        for _ in 0..<GameRules.playTapsNeeded { earned += game.registerWaterTap(now: morning) }
        #expect(earned == GameRules.playReward)
        // More taps the same day pay nothing.
        #expect(game.registerWaterTap(now: morning) == 0)
        #expect(game.data.moti == GameRules.playReward)

        // Next day the mission starts again.
        let tomorrow = morning.addingTimeInterval(86_400)
        #expect(game.playTapsToday(now: tomorrow) == 0)
        for _ in 0..<GameRules.playTapsNeeded { game.registerWaterTap(now: tomorrow) }
        #expect(game.data.moti == GameRules.playReward * 2)
    }

    @Test func blankBubblesStartsWhite() {
        let game = GameState(store: .inMemory())
        #expect(game.bubbles?.paint.isBlank == true)
        #expect(FishPaint.classic.isFullyPainted)
    }
}

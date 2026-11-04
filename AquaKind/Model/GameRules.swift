import SwiftUI

/// All the game's numbers and rules in one place, as plain functions.
/// No UI and no saving here, so every rule can be unit-tested
/// (see AquaKindTests/GameRulesTests.swift).
enum GameRules {
    // MARK: Name

    static let maxNameLength = 15

    /// Cleans what the child typed. Returns nil if it can't be used as a name.
    /// Only letters (any language, so Hindi names work) and single spaces.
    static func cleanedName(_ raw: String) -> String? {
        let words = raw.split(whereSeparator: \.isWhitespace)
        let name = words.joined(separator: " ")
        guard !name.isEmpty, name.count <= maxNameLength else { return nil }
        guard name.allSatisfy({ $0.isLetter || $0 == " " }) else { return nil }
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// Picks a name out of what the child said into the mic.
    /// Kids say "Sunny" or "his name is Sunny", so we take the last word.
    static func nameFromSpeech(_ heard: String) -> String? {
        let words = heard.split(whereSeparator: { !$0.isLetter })
        guard let last = words.last else { return nil }
        return cleanedName(String(last))
    }

    // MARK: Days

    /// "Day 12 with Bubbles": the start day is day 1.
    static func dayNumber(start: Date, now: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: now)).day ?? 0
        return max(1, days + 1)
    }

    // MARK: Needs (the rings on the left rail)

    /// Food drains to red (30%) about 6 hours after a meal.
    static let foodDrainPerHour = 0.7 / 6
    /// The glass gets a little dirtier every day.
    static let cleanDrainPerDay = 0.35

    static func foodLevel(lastFed: Date?, now: Date) -> Double {
        guard let lastFed else { return 0.2 }
        let hours = now.timeIntervalSince(lastFed) / 3600
        return clamp01(1 - hours * foodDrainPerHour)
    }

    static func cleanLevel(lastCleaned: Date?, now: Date) -> Double {
        guard let lastCleaned else { return 0.5 }
        let days = now.timeIntervalSince(lastCleaned) / 86_400
        return clamp01(1 - days * cleanDrainPerDay)
    }

    // MARK: Play mission

    /// Tap the water this many times for the daily Play mission.
    static let playTapsNeeded = 10
    static let playReward = 5
    /// After this many taps in a row Bubbles giggles.
    static let giggleAfterTaps = 5

    // MARK: Aqua Art

    /// Moti for painting Bubbles the first time (onboarding: "Painted Bubbles +10").
    static let firstPaintReward = 10

    // MARK: Chapters (Good Days unlock the story)

    /// Good Days needed to reach chapter 2, 3, 4, 5…
    static let chapterThresholds = [3, 10, 20, 35]

    static func chapter(goodDays: Int) -> Int {
        1 + chapterThresholds.filter { goodDays >= $0 }.count
    }

    /// Good Days needed for the next chapter, or nil after the last one.
    static func nextChapterTarget(goodDays: Int) -> Int? {
        chapterThresholds.first { goodDays < $0 }
    }

    private static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
}

/// How a need ring looks: green, amber below 60%, red below 30%.
enum NeedLevel: Equatable {
    case good, low, urgent

    init(_ value: Double) {
        switch value {
        case ..<0.3: self = .urgent
        case ..<0.6: self = .low
        default: self = .good
        }
    }

    var color: Color {
        switch self {
        case .good: Theme.leaf
        case .low: Theme.amber
        case .urgent: Theme.alertRed
        }
    }
}

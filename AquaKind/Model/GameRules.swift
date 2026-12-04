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

    // MARK: Stars (the only currency)
    //
    // Stars come from two things only: caring for the fish (meals, cleaning,
    // play, Tank Day, a Good Day) and making things in Aqua Art. They are
    // spent on one thing only: making the aquarium bigger (Profile).

    /// Stars for each new thing made in Aqua Art (a fish, a plant or a decoration).
    static let makeReward = 10

    private static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }

    /// Theme aquariums (festivals, national and state days, world days and
    /// seasons; see docs/Festival_Tanks_Concept.md). False hides the whole feature.
    static let themesOn = true
    /// Themes open once My Tank has this much the child made (Bubbles counts
    /// as a fish): first learn to build your own aquarium, then make new ones.
    static let themesNeedFish = 3
    static let themesNeedPlants = 2
    static let themesNeedDecor = 2

    // MARK: Trust

    /// How much a fish trusts you at the start (0…100).
    static func startTrust(_ fish: Fish) -> Int {
        switch fish.kind {
        case .bubbles: 30
        case .family: 60
        case .round: 15
        }
    }

    /// From this much trust a fish eats right at your glove in the dive.
    static let gloveTrust = 50

    // MARK: Weekly Tank Day

    /// Water change and algae scraping, once a week.
    static let tankDayEvery: TimeInterval = 7 * 86_400

    static func weeklyDue(last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= tankDayEvery
    }

    static let tankDayReward = 15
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

//
//  Personality.swift
//  AquaKind
//
//  Created by Piyush Pareek on 05/11/26.
//

import Foundation

/// How a fish swims (and, from Part C3, how it talks). The child picks it
/// when making a new fish; Bubbles is curious.
enum Personality: String, Codable, CaseIterable, Identifiable {
    case curious, shy, bossy, playful, sleepy
    var id: String { rawValue }

    var title: String {
        switch self {
        case .curious: "Curious"
        case .shy: "Shy"
        case .bossy: "Bossy"
        case .playful: "Playful"
        case .sleepy: "Sleepy"
        }
    }

    var emoji: String {
        switch self {
        case .curious: "🔍"
        case .shy: "🙈"
        case .bossy: "👑"
        case .playful: "🎈"
        case .sleepy: "😴"
        }
    }

    /// One line for the personality cards in Aqua Art.
    var blurb: String {
        switch self {
        case .curious: "Explores everything first"
        case .shy: "Hides at the back"
        case .bossy: "Swims where it likes"
        case .playful: "Zooms and plays"
        case .sleepy: "Loves a nap on the sand"
        }
    }

    /// Swimming style: how fast and how wiggly (used to set the pace of
    /// each fish in every tank).
    struct Swim {
        /// Top speed.
        let speed: Float
        /// Up-and-down bobbing while swimming.
        let zigzag: Float
        /// Chance of picking a nap on the sand instead of a new place.
        let restChance: Float
        /// How deep it likes to go: -1.7 is the far back, 0.2 right at the glass.
        let depth: ClosedRange<Float>
    }

    var swim: Swim {
        switch self {
        case .curious: Swim(speed: 0.14, zigzag: 0, restChance: 0, depth: -1.1...0.2)
        case .shy: Swim(speed: 0.1, zigzag: 0, restChance: 0.15, depth: -1.7 ... -0.8)
        case .bossy: Swim(speed: 0.16, zigzag: 0, restChance: 0, depth: -1.3...0.15)
        case .playful: Swim(speed: 0.21, zigzag: 0.08, restChance: 0, depth: -1.5...0.2)
        case .sleepy: Swim(speed: 0.07, zigzag: 0, restChance: 0.5, depth: -1.4 ... -0.3)
        }
    }

    /// Comes over to look when you tap the water. (Everyone comes to see
    /// something new, like a plant.)
    var comesToLook: Bool { self == .curious || self == .playful }

    /// Taps it enjoys before getting grumpy (nil = loves them all).
    var patience: Int? {
        switch self {
        case .curious, .playful: nil
        case .bossy: 5
        case .shy, .sleepy: 2
        }
    }

}
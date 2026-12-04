import SwiftUI

/// What the child picks when they build Bubbles a home (onboarding).
/// Prototype: 1-Onboarding-02a … 02f.
struct TankLook: Codable, Equatable {
    var shape: TankShapeKind = .round
    var sand: SandKind = .golden
    var rock: StarterRock = .arch
    /// The hills the child shaped in the sand with a finger: heights along the
    /// tank from left to right (share of the tank's height, 0 = flat).
    /// nil for tanks built before sand shaping (they keep the usual sand).
    var sandShape: [Double]? = nil
    /// How long the tank is (0 = short, 1 = long), from the slider when
    /// building it. nil for older tanks (the longest).
    var length: Double? = nil

    var lengthValue: Double { min(1, max(0, length ?? 1)) }
    /// Tanks built from 24 Nov 2026 have no ready-made rock: the child makes
    /// their own decorations. nil = an older tank, which keeps its rock.
    var hasRock: Bool? = nil
    /// The rock to draw, if the tank has one.
    var starterRock: StarterRock? { hasRock == false ? nil : rock }
    /// How many times the tank has been made bigger (0 = as built, up to 9:
    /// ten sizes). Bought with stars in Profile, any time there are enough.
    var size: Int? = nil
    var sizeLevel: Int { min(Self.maxSize, max(0, size ?? 0)) }
    static let maxSize = 9

    /// Tanks built before the length slider (23 Nov 2026) were already huge:
    /// they keep their old room and length, with no upgrades.
    var isOldTank: Bool { length == nil }

    /// How many screens wide the home tank is (swipe to look along it).
    /// Each bigger size makes it longer (kept under 8 screens so it stays smooth).
    var homeTankWidth: CGFloat {
        let base = 1.8 + 1.6 * lengthValue
        guard !isOldTank else { return base }
        return min(8, base * (1 + 0.25 * CGFloat(sizeLevel)))
    }

    /// Front to back: each bigger size also makes the tank a little wider
    /// (6% per size, about 1.5× at the biggest), not only longer. Shows in
    /// the 3D views, where you can look into the tank from the side.
    var depthScale: CGFloat {
        guard !isOldTank else { return 1 }
        return 1 + 0.06 * CGFloat(sizeLevel)
    }

    /// How many things fit: 10, then 10 more with every bigger size (100 at the biggest).
    var capacity: Int { isOldTank ? 80 : 10 * (sizeLevel + 1) }

    /// Stars for the next bigger size (nil at the biggest). Each step costs a
    /// little more, so there's always something to save up for.
    var nextSizeCost: Int? {
        guard !isOldTank, sizeLevel < Self.maxSize else { return nil }
        return [50, 100, 150, 200, 300, 400, 500, 650, 800][sizeLevel]
    }
}

enum TankShapeKind: String, Codable, CaseIterable, Identifiable {
    case round, classic, wide
    var id: String { rawValue }

    var title: String {
        switch self {
        case .round: "Round"
        case .classic: "Classic"
        case .wide: "Wide"
        }
    }

    var subtitle: String {
        switch self {
        case .round: "Soft curves all around"
        case .classic: "Tall, with room to grow"
        case .wide: "Long, for lots of swimming"
        }
    }
}

enum SandKind: String, Codable, CaseIterable, Identifiable {
    case golden, white, pink, dark
    var id: String { rawValue }

    var title: String {
        switch self {
        case .golden: "Golden"
        case .white: "White"
        case .pink: "Pink"
        case .dark: "Dark"
        }
    }

    var subtitle: String {
        switch self {
        case .golden: "Like the beach"
        case .white: "Bright and clean"
        case .pink: "Like a coral island"
        case .dark: "Makes colours pop"
        }
    }

    var color: Color {
        switch self {
        case .golden: Theme.sand
        case .white: Color(hex: 0xF4F1E6)
        case .pink: Color(hex: 0xF9C9CF)
        case .dark: Color(hex: 0x7A6F66)
        }
    }
}

enum StarterRock: String, Codable, CaseIterable, Identifiable {
    case pebbles, bigRock, arch
    var id: String { rawValue }

    var title: String {
        switch self {
        case .pebbles: "Pebbles"
        case .bigRock: "Big rock"
        case .arch: "Rock arch"
        }
    }

    var subtitle: String {
        switch self {
        case .pebbles: "Lots of little stones"
        case .bigRock: "Something to swim around"
        case .arch: "A hiding place! Fish love these"
        }
    }

    /// The decoration it becomes in the home tank (a free first decoration).
    var decor: DecorKind {
        switch self {
        case .pebbles: .smoothRocks
        case .bigRock: .driftwood
        case .arch: .coralArch
        }
    }
}

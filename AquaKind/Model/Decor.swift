import Foundation

// Decorations and the tank's space (prototype 2-Daily-12a/b/c-inventory). Everything in the tank takes space; the tank
// grows when the child spends stars to make it bigger.

enum DecorKind: String, Codable, CaseIterable, Identifiable {
    case smoothRocks, seashells, starfish, littleCastle, diya, treasureChest, shellBed, coconutHut, leafHammock,
         coralArch, anchor, driftwood, bubbler, mushroomHouse, lilyBed
    var id: String { rawValue }

    var title: String {
        switch self {
        case .smoothRocks: "Smooth Rocks"
        case .seashells: "Seashell Set"
        case .starfish: "Starfish"
        case .littleCastle: "Fish Castle"
        case .diya: "Diya Lantern"
        case .treasureChest: "Treasure Chest"
        case .shellBed: "Clam Shell Bed"
        case .coconutHut: "Coconut Hut"
        case .leafHammock: "Leaf Hammock"
        case .coralArch: "Coral Arch"
        case .anchor: "Old Anchor"
        case .driftwood: "Driftwood Cave"
        case .bubbler: "Bubble Stone"
        case .mushroomHouse: "Mushroom House"
        case .lilyBed: "Lily Pad Bed"
        }
    }

    var emoji: String {
        switch self {
        case .smoothRocks: "🪨"
        case .seashells: "🐚"
        case .starfish: "⭐️"
        case .littleCastle: "🏰"
        case .diya: "🪔"
        case .treasureChest: "🧰"
        case .shellBed: "🦪"
        case .coconutHut: "🥥"
        case .leafHammock: "🍃"
        case .coralArch: "🪸"
        case .anchor: "⚓️"
        case .driftwood: "🪵"
        case .bubbler: "🫧"
        case .mushroomHouse: "🍄"
        case .lilyBed: "🪷"
        }
    }

    /// How much room it takes in the tank.
    /// Every decoration takes one spot (simple for kids: one thing, one spot).
    var space: Int { 1 }

    /// Fish need somewhere to hide when they feel shy.
    var isHidingPlace: Bool {
        [.littleCastle, .treasureChest, .smoothRocks, .coconutHut, .coralArch, .driftwood, .mushroomHouse].contains(self)
    }

    /// A bed: fish sleep here at night (and sleepy fish nap here by day).
    var isBed: Bool { [.shellBed, .coconutHut, .leafHammock, .littleCastle, .mushroomHouse, .lilyBed].contains(self) }

    var blurb: String {
        switch self {
        case .smoothRocks: "A hiding place for shy fish"
        case .seashells: "Pretty shells for the sand"
        case .starfish: "A friendly star on the sand"
        case .littleCastle: "Tap it to look inside! Fish sleep and hide here"
        case .diya: "A glowing light for Diwali"
        case .treasureChest: "A chest full of bubbles"
        case .shellBed: "A soft bed for sleepy fish"
        case .coconutHut: "A cosy hut to sleep in"
        case .leafHammock: "Swing and snooze in the leaves"
        case .coralArch: "Swim through it, again and again"
        case .anchor: "From an old ship, long ago"
        case .driftwood: "A dark little cave to hide in"
        case .bubbler: "Bubbles fish love to chase"
        case .mushroomHouse: "A tiny house with a round door"
        case .lilyBed: "A floating bed under the light"
        }
    }

    /// Where it sits (prototype 1194 × 834 space) and how big. Big things
    /// stand at the back, small things in front, each in its own place, so
    /// even a full tank looks tidy.
    var spot: (x: CGFloat, y: CGFloat, size: CGFloat) {
        switch self {
        // Back row
        case .mushroomHouse: (330, 702, 84)
        case .coralArch: (560, 700, 96)
        case .littleCastle: (830, 686, 132)
        case .coconutHut: (1010, 712, 84)
        // Middle row
        case .driftwood: (700, 742, 76)
        case .treasureChest: (450, 750, 68)
        case .anchor: (930, 752, 62)
        case .leafHammock: (380, 626, 62)
        case .bubbler: (620, 772, 48)
        // Front row
        case .smoothRocks: (262, 782, 60)
        case .shellBed: (520, 800, 50)
        case .seashells: (770, 802, 40)
        case .lilyBed: (985, 800, 48)
        case .starfish: (1080, 792, 44)
        case .diya: (190, 792, 48)
        }
    }
}

/// A decoration the child owns. Stored ones wait in the Inventory.
struct Decor: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: DecorKind
    var inTank = true
    /// Moved by hand in the tank (nil: its usual spot).
    var place: ItemPlace? = nil
}

extension PlantKind {
    /// How much room a plant takes.
    /// Every plant takes one spot.
    var space: Int { 1 }

    /// Tall plants give fish a place to hide.
    var isHidingPlace: Bool { [.tallWeed, .kelp, .bambooReed, .fernBush].contains(self) }
}


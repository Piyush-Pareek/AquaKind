import Foundation

// Things the child makes in Aqua Art for the tank floor, besides the plant
// outlines (those stay `Plant`): decor outlines they coloured, and plants or
// decorations they drew freehand.

/// Where in the tank something sits: tall things at the back, small in front.
/// Where the child put something in the tank (moved by hand): the middle of
/// its base in the 1194 × 834 design space, and how big it is (1 = normal).
struct ItemPlace: Codable, Equatable {
    var x: Double
    var y: Double
    var scale: Double = 1
}

/// One thing in the tank that can be picked up and moved.
enum TankItemID: Hashable {
    case plant(UUID)
    case decor(UUID)
    case art(UUID)
}

enum TankRow: String, Codable, CaseIterable, Identifiable {
    case back, middle, front
    var id: String { rawValue }

    var title: String {
        switch self {
        case .back: "Back"
        case .middle: "Middle"
        case .front: "Front"
        }
    }

    var blurb: String {
        switch self {
        case .back: "Big and tall things"
        case .middle: "Right in the middle"
        case .front: "Small things, up close"
        }
    }

    /// The sand line for this row, in the 1194 × 834 design space.
    var baseY: CGFloat {
        switch self {
        case .back: 692
        case .middle: 748
        case .front: 800
        }
    }

    /// How tall a drawn plant is here (design points).
    var plantHeight: CGFloat {
        switch self {
        case .back: 260
        case .middle: 200
        case .front: 140
        }
    }

    /// How tall a decoration is here (design points).
    var decorHeight: CGFloat {
        switch self {
        case .back: 140
        case .middle: 110
        case .front: 80
        }
    }
}

/// Decorations the child can colour, like the plant outlines.
/// Each has a few parts that take one colour each (tap to fill).
enum DecorOutline: String, Codable, CaseIterable, Identifiable {
    case castle, chest, shell, mushroomHouse, anchor, starfish
    var id: String { rawValue }

    var title: String {
        switch self {
        case .castle: "Fish castle"
        case .chest: "Treasure chest"
        case .shell: "Clam shell"
        case .mushroomHouse: "Mushroom house"
        case .anchor: "Old anchor"
        case .starfish: "Starfish"
        }
    }

    var blurb: String {
        switch self {
        case .castle: "Fish sleep and hide here"
        case .chest: "Full of bubbles"
        case .shell: "With a pearl inside"
        case .mushroomHouse: "A tiny round door"
        case .anchor: "From an old ship"
        case .starfish: "A friendly star"
        }
    }

    /// The parts, bottom layer first (taps pick the top-most part).
    var parts: [String] {
        switch self {
        case .castle: ["walls", "roofs", "door", "flag"]
        case .chest: ["box", "lid", "lock"]
        case .shell: ["shell", "pearl"]
        case .mushroomHouse: ["house", "cap", "door", "spots"]
        case .anchor: ["anchor", "ring"]
        case .starfish: ["star", "spots"]
        }
    }

    /// The row it looks best in.
    var row: TankRow {
        switch self {
        case .castle, .mushroomHouse: .back
        case .chest, .anchor: .middle
        case .shell, .starfish: .front
        }
    }

    var isHidingPlace: Bool { [.castle, .chest, .mushroomHouse].contains(self) }
    var isBed: Bool { [.castle, .shell, .mushroomHouse].contains(self) }
}

/// Something made in Aqua Art that sits on the tank floor.
struct TankArt: Codable, Identifiable, Equatable {
    enum Category: String, Codable { case plant, decor }

    var id = UUID()
    var category: Category
    /// A coloured decor outline. nil = drawn freehand.
    var outline: DecorOutline?
    /// Outline colours by part name (0xRRGGBB).
    var paint: [String: UInt32] = [:]
    /// The freehand drawing as a cut-out picture (PNG, its base at the bottom).
    var art: Data?
    /// Width ÷ height of `art`.
    var aspect: Double = 1
    /// The freehand drawing itself (PencilKit), so it can be drawn on again.
    var drawing: Data?
    var row: TankRow
    /// The middle of its base, in the 1194-wide design space.
    var x: Double
    var inTank = true
    /// Brush lines over a decor outline (PencilKit, in `DecorOutlineView.box`
    /// from its top-left). nil for freehand pieces and older saves.
    var strokes: Data? = nil
    /// The paint-bucket colours under a freehand drawing (PNG, page-sized).
    var fills: Data? = nil
    /// Moved by hand in the tank (nil: its row and x).
    var place: ItemPlace? = nil
    /// Its name and its eyes and smile (drawn pieces can have them too, like fish).
    var name: String? = nil
    var face: FishFace? = nil

    var isFreehand: Bool { outline == nil }

    var title: String {
        if let outline { return outline.title }
        return category == .plant ? "My own plant" : "My own decoration"
    }

    /// Plants sway; decorations don't.
    var sways: Bool { category == .plant }

    var isHidingPlace: Bool {
        if let outline { return outline.isHidingPlace }
        return category == .plant && row == .back
    }

    var isBed: Bool { outline?.isBed ?? false }

    /// Design-space height in the tank.
    var height: CGFloat {
        category == .plant ? row.plantHeight : row.decorHeight
    }
}

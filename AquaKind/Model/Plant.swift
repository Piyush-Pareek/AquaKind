import SwiftUI

/// The three plants a child can make (from the "Make a plant" prototype).
enum PlantKind: String, Codable, CaseIterable, Identifiable {
    case tallWeed, lotus, grassTuft, kelp, coralFan, bambooReed, fernBush, anemone
    var id: String { rawValue }

    var title: String {
        switch self {
        case .tallWeed: "Tall weed"
        case .lotus: "Lotus"
        case .grassTuft: "Grass tuft"
        case .kelp: "Kelp"
        case .coralFan: "Coral fan"
        case .bambooReed: "Water reeds"
        case .fernBush: "Fern bush"
        case .anemone: "Sea anemone"
        }
    }

    /// Where it grows in the tank: tall things at the back, short in front.
    var spot: String {
        switch self {
        case .tallWeed: "Grows at the back"
        case .lotus: "Floats in the middle"
        case .grassTuft: "Sits in the front"
        case .kelp: "Sways at the back"
        case .coralFan: "Fans out at the back"
        case .bambooReed: "Stands at the back"
        case .fernBush: "Bushy in the middle"
        case .anemone: "Wiggles in the front"
        }
    }
}

/// The two paintable parts of every plant. The stems stay green.
enum PlantPart: String, Codable, CaseIterable {
    case leaves, tips

    /// What a child would call this part on this plant.
    func title(for kind: PlantKind) -> String {
        switch (self, kind) {
        case (.leaves, .lotus): "lily pad"
        case (.leaves, .coralFan): "fan"
        case (.leaves, .anemone): "body"
        case (.leaves, _): "leaves"
        case (.tips, .lotus): "flower"
        case (.tips, .grassTuft): "buds"
        case (.tips, .tallWeed): "tips"
        case (.tips, .kelp): "floats"
        case (.tips, .coralFan): "polyps"
        case (.tips, .bambooReed): "fluffy tops"
        case (.tips, .fernBush): "berries"
        case (.tips, .anemone): "tentacles"
        }
    }
}

struct PlantPaint: Codable, Hashable {
    var colors: [PlantPart: UInt32] = [:]
    /// Brush, crayon and pencil lines on top (PencilKit, in `PlantView.box`
    /// from its top-left). nil in older saves.
    var strokes: Data?

    func color(for part: PlantPart) -> Color? {
        colors[part].map { Color(hex: $0) }
    }

    var isBlank: Bool { colors.isEmpty && strokes == nil }
    var isComplete: Bool { colors.count == PlantPart.allCases.count }
}

/// A plant the child made, growing in the home tank.
struct Plant: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: PlantKind
    var paint: PlantPaint
    /// False when the child put it away in the Inventory. Optional so older
    /// saves still load (nil = in the tank).
    var inTank: Bool?
    /// Moved by hand in the tank (nil: its usual spot).
    var place: ItemPlace?

    var isInTank: Bool { inTank ?? true }
}

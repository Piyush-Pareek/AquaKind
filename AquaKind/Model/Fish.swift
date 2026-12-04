import SwiftUI

/// One fish in the child's tank.
struct Fish: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        /// The hero fish the child paints in onboarding.
        case bubbles
        /// The simple round fish from the free trace.
        case round
        /// Bubbles' family, who join the story (Mumma).
        case family
    }

    var id = UUID()
    var name: String
    var kind: Kind
    var paint: FishPaint
    /// Free brush/crayon strokes (a PencilKit drawing), stored in the fish's own
    /// 270 × 230 drawing box.
    var strokes: Data?
    /// True once the child traced the outline (or chose "Colour me!"), so the
    /// fish gets its clean, solid outline. Optional so older saves still load.
    var outlineDone: Bool?
    /// How this fish swims and talks (picked when the child makes it).
    /// Optional so older saves still load.
    var personality: Personality?

    /// The personality to use: Bubbles is curious, others default to playful.
    var traits: Personality { personality ?? (kind == .bubbles ? .curious : .playful) }
    /// The outline the child picked for a new fish. Optional so older saves still load.
    var shape: FishShape?
    /// True if the child traced the outline and kept their own lines.
    var ownOutline: Bool?
    var bodyShape: FishShape { shape ?? .bubbly }
    /// False while the fish visits its little round pot (Inventory).
    var inTank: Bool?
    /// How well it does each trick (0…100). Every fish can try every trick
    /// from the start (wobbly at first); treats make it better.
    var tricks: [Trick: Int]?
    /// A fish the child drew freehand in Aqua Art: the cut-out picture (PNG,
    /// facing right) that swims in the tank. nil for outline fish.
    var art: Data?
    /// The freehand drawing itself (PencilKit), so it can be drawn on again.
    var drawing: Data?
    /// Real eyes and a mouth on a drawn fish (nil = none / older saves).
    var face: FishFace?
    /// The paint-bucket colours under the drawing (PNG, page-sized), so it
    /// can be opened and edited later with its colours.
    var fills: Data?

    /// How big a drawn fish swims (1 = normal, 0.5…2). Optional so older saves still load.
    var size: Double?
    var sizeValue: Double { min(2, max(0.5, size ?? 1)) }

    var isInTank: Bool { inTank ?? true }
    /// Drawn freehand (swims as the child's own picture, in 2D).
    var isDrawn: Bool { art != nil }

    func skill(_ trick: Trick) -> Int? {
        tricks?[trick] ?? 10
    }

    /// Tricks it knows (at least a little).
    var knownTricks: [Trick] { Trick.allCases.filter { skill($0) != nil } }
    /// Still white, like Bubbles after the rain.
    var isBlank: Bool { paint.isBlank && strokes == nil && art == nil }

    /// Solid outline or dotted guide. Fish painted before tracing existed
    /// count as done if they have any colour.
    var hasOutline: Bool { outlineDone ?? !isBlank }

    static func newBubbles() -> Fish {
        Fish(name: "Bubbles", kind: .bubbles, paint: FishPaint())
    }
}

/// The colour the child chose for each paintable part, stored as hex.
/// `nil` means "not painted yet": the part is drawn white with a dashed outline,
/// exactly like Bubbles after the rain washed his colours away.
struct FishPaint: Codable, Hashable {
    enum Part: String, Codable, CaseIterable, Identifiable {
        case body, tail, fins, sideFin, stripe
        var id: String { rawValue }
        var title: String {
            switch self {
            case .body: "Body"
            case .tail: "Tail"
            case .fins: "Fins"
            case .sideFin: "Side fin"
            case .stripe: "Stripe"
            }
        }
    }

    var colors: [Part: UInt32] = [:]

    func color(for part: Part) -> Color? {
        colors[part].map { Color(hex: $0) }
    }

    var paintedCount: Int { colors.count }
    var isFullyPainted: Bool { colors.count == Part.allCases.count }
    var isBlank: Bool { colors.isEmpty }

    /// The look from the prototype, handy for previews and the daily screens.
    static let classic = FishPaint(colors: [
        .body: 0xFF8A4C, .tail: 0xFFB347, .fins: 0xFFB347, .sideFin: 0xFFB347, .stripe: 0x8E7CF0,
    ])
}

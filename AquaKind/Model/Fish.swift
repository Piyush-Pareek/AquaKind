import SwiftUI

/// One fish in the child's tank.
struct Fish: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        /// The hero fish the child paints in onboarding.
        case bubbles
        /// The simple round fish from the free trace.
        case round
    }

    var id = UUID()
    var name: String
    var kind: Kind
    var paint: FishPaint
    /// Free brush/crayon strokes (a PencilKit drawing), stored in the fish's own
    /// 270 × 230 drawing box. Rendered as an image, this is also the texture
    /// we will wrap onto the 3D fish.
    var strokes: Data?
    /// True once the child traced the outline (or chose "Colour me!"), so the
    /// fish gets its clean, solid outline. Optional so older saves still load.
    var outlineDone: Bool?

    /// Still white, like Bubbles after the rain.
    var isBlank: Bool { paint.isBlank && strokes == nil }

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

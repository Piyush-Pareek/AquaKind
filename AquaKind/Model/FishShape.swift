import CoreGraphics

/// The outline a child picks for a new fish: each shape stretches the 2D
/// Bubbles drawing. The painting itself always stays in the normal
/// 270 × 230 box, so the child's strokes always line up with it.
enum FishShape: String, Codable, CaseIterable, Identifiable {
    case bubbly, puffy, zippy, tiny
    var id: String { rawValue }

    var title: String {
        switch self {
        case .bubbly: "Bubbly"
        case .puffy: "Puffy"
        case .zippy: "Zippy"
        case .tiny: "Tiny"
        }
    }

    var blurb: String {
        switch self {
        case .bubbly: "Round and friendly"
        case .puffy: "Big and fluffy"
        case .zippy: "Long and fast"
        case .tiny: "Small and cute"
        }
    }

    /// How the flat drawing is stretched (width, height).
    var stretch: CGSize {
        switch self {
        case .bubbly: CGSize(width: 1, height: 1)
        case .puffy: CGSize(width: 0.92, height: 1.16)
        case .zippy: CGSize(width: 1.24, height: 0.8)
        case .tiny: CGSize(width: 0.72, height: 0.72)
        }
    }
}

import SwiftUI

/// A Canvas that can be very wide. One Canvas is drawn into a single picture,
/// and the iPad can't make a picture wider than a few thousand pixels: in a
/// long aquarium (the bigger sizes in Profile) the water simply stopped
/// halfway. This draws the same thing in side-by-side tiles, each one
/// showing its own slice of the whole.
struct TiledCanvas: View {
    /// The widest one tile may be, in points (well under the limit at 2× or 3×).
    var maxTile: CGFloat = 1800
    /// Draws the whole thing at `size` (the full width): each tile shows its slice.
    let renderer: (inout GraphicsContext, CGSize) -> Void

    init(maxTile: CGFloat = 1800, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {
        self.maxTile = maxTile
        self.renderer = renderer
    }

    var body: some View {
        GeometryReader { geo in
            let full = geo.size
            let count = max(1, Int((full.width / maxTile).rounded(.up)))
            let width = full.width / CGFloat(count)
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { i in
                    Canvas { context, _ in
                        context.translateBy(x: -CGFloat(i) * width, y: 0)
                        renderer(&context, full)
                    }
                    .frame(width: width, height: full.height)
                }
            }
        }
    }
}

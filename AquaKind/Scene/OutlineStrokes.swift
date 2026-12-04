import PencilKit
import SwiftUI

/// Brush, crayon and pencil lines painted over an outline (a plant or a
/// decoration), drawn inside it wherever it's shown. The lines are stored
/// in the outline's own box (0,0 = the box's top-left), like a fish's strokes.
enum OutlineStrokes {
    private static var cache: [Data: Image] = [:]

    /// The lines as a picture of the box (sharp enough for the Aqua Art page).
    static func image(_ data: Data, box: CGSize) -> Image? {
        if let hit = cache[data] { return hit }
        guard let drawing = try? PKDrawing(data: data), !drawing.strokes.isEmpty else { return nil }
        var rendered: UIImage?
        // Light mode, so colours stay exactly as picked.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            rendered = drawing.image(from: CGRect(origin: .zero, size: box), scale: 3)
        }
        guard let rendered else { return nil }
        let image = Image(uiImage: rendered)
        if cache.count > 30 { cache.removeAll() }
        cache[data] = image
        return image
    }

    /// Draws the lines into a Canvas already moved into the outline's
    /// coordinates (box origin at `box.origin`), kept inside `region`.
    static func draw(_ data: Data?, box: CGRect, clippedTo region: Path, in context: inout GraphicsContext) {
        guard let data, let image = image(data, box: box.size) else { return }
        context.drawLayer { layer in
            layer.clip(to: region)
            layer.draw(image, in: box)
        }
    }
}

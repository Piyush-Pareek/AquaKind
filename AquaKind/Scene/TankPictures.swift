import SwiftUI
import UIKit

/// Everything in the child's tank as flat pictures (for the standing
/// cut-outs in Dive and in the room view): their plants, decorations and
/// the things they made in Aqua Art.
@MainActor
enum TankPictures {
    struct Piece {
        let image: CGImage
        /// Rough size, so a castle stands taller than a shell.
        let weight: Float
    }

    static func pieces(plants: [Plant], decor: [Decor], art: [TankArt], rock: StarterRock?) -> [Piece] {
        var out: [Piece] = []
        for plant in plants {
            if let image = render(PlantView(kind: plant.kind, paint: plant.paint, scale: 0.6).frame(width: 210, height: 336)) {
                out.append(Piece(image: image, weight: plant.kind == .grassTuft ? 0.7 : 1))
            }
        }
        for item in decor where item.kind != rock?.decor {
            if let image = render(Text(item.kind.emoji).font(.system(size: 160))) {
                out.append(Piece(image: image, weight: 0.5 + 0.25 * Float(item.kind.space)))
            }
        }
        for item in art where item.inTank {
            if let outline = item.outline {
                if let image = render(DecorOutlineView(outline: outline, paint: item.paint, scale: 0.8, strokes: item.strokes)) {
                    out.append(Piece(image: image, weight: 1))
                }
            } else if let png = item.art, let image = UIImage(data: png)?.cgImage {
                out.append(Piece(image: image, weight: item.category == .plant ? 1 : 0.9))
            }
        }
        return out
    }

    private static func render(_ view: some View) -> CGImage? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.cgImage
    }
}

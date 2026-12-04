import RealityKit
import SwiftUI

/// A fish as a flat picture card, for the places that are a 3D room around
/// the child (Tank on table, Dive, AR). The fish itself is never 3D: the card
/// shows exactly the child's 2D fish (their own drawing with its face, or the
/// 2D Bubbles with the child's colours). Its nose points along +x, the way
/// every swimmer in those screens turns a fish.
@MainActor
enum FishCard {
    /// A card `length` metres long, or nil if the picture couldn't be made.
    static func make(for fish: Fish, length: Float) async -> Entity? {
        guard let image = picture(of: PaintedFishArt.drawable(fish)),
              let texture = try? await TextureResource(image: image, options: .init(semantic: .color)) else { return nil }
        var material = UnlitMaterial()
        material.color = .init(texture: .init(texture))
        material.blending = .transparent(opacity: .init(floatLiteral: 1))
        // Seen from behind too (it just looks mirrored).
        material.faceCulling = .none
        let height = length * Float(image.height) / Float(max(1, image.width))
        return ModelEntity(mesh: .generatePlane(width: length, height: height), materials: [material])
    }

    /// The fish's picture, with its eyes and smile if the child gave it some.
    private static func picture(of fish: Fish) -> CGImage? {
        guard let png = fish.art, let base = ArtImageCache.image(png) else { return nil }
        let aspect = max(0.2, ArtImageCache.aspect(png))
        let size = CGSize(width: 512, height: 512 / aspect)
        let view = ZStack {
            base.resizable().interpolation(.high)
            if let face = fish.face {
                DrawnFaceView(face: face, size: size, time: 0)
            }
        }
        .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.isOpaque = false
        return renderer.cgImage
    }
}

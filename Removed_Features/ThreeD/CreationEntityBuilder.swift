import RealityKit
import UIKit

/// Turns `GeometryData` + the artwork into a RealityKit entity that matches
/// the story fish: matte (roughness 0.55), no metal, the child's colours.
@MainActor
enum CreationEntityBuilder {
    enum BuildError: Error { case noTexture }

    /// - Parameter height: how tall/long the creation is in the scene (metres).
    /// - Returns: a model whose pivot is in the middle of its bottom edge
    ///   (so plants and decorations sit on the sand, and plants sway from the root).
    static func makeModel(_ output: CreationPipeline.Output, size: Float = 0.3) async throws -> ModelEntity {
        let g = output.geometry
        var descriptor = MeshDescriptor(name: "creation")
        descriptor.positions = MeshBuffers.Positions(g.positions)
        descriptor.normals = MeshBuffers.Normals(g.normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(g.uvs)
        descriptor.primitives = .triangles(g.indices)
        let mesh = try MeshResource.generate(from: [descriptor])

        guard let image = output.texture.makeCGImage() else { throw BuildError.noTexture }
        let texture = try await TextureResource(image: image, options: .init(semantic: .color))
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: .white, texture: .init(texture))
        material.roughness = 0.55
        material.metallic = 0.0

        let model = ModelEntity(mesh: mesh, materials: [material])
        let longest = max(g.size.x, g.size.y, 1e-4)
        let s = size / longest
        model.scale = [s, s, s]
        // Bottom-centre to the origin.
        model.position = [-(g.boundsMin.x + g.size.x / 2) * s, -g.boundsMin.y * s, 0]
        return model
    }
}

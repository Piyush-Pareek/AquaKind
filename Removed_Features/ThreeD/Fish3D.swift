import RealityKit
import SwiftUI

// The 3D Bubbles (Resources/Bubbles.usdz, made in Blender from
// docs/3D-Fish-Blender-Brief.md), wearing the child's own painting.

// MARK: - The child's painting as a texture

enum FishSkin {
    /// Pixels per drawing unit: the 270 × 230 box becomes 1080 × 920.
    static let pixelScale: CGFloat = 4

    /// The same painting is often shown in two places (tank, mirror, viewer),
    /// so finished skins are kept for a while instead of drawn again.
    private static var cache: [Int: CGImage] = [:]

    static func key(for fish: Fish, sad: Bool, scale: CGFloat) -> Int {
        var hasher = Hasher()
        hasher.combine(fish.paint)
        hasher.combine(fish.strokes)
        hasher.combine(fish.hasOutline)
        hasher.combine(fish.ownOutline)
        hasher.combine(sad)
        hasher.combine(scale)
        return hasher.finalize()
    }

    /// Renders the fish's colours, brush strokes and outline (no face) into
    /// the drawing box. The model's UV map is that same box, so every colour
    /// lands where the child put it.
    static func image(for fish: Fish, sad: Bool, scale: CGFloat = pixelScale) -> CGImage? {
        let key = key(for: fish, sad: sad, scale: scale)
        if let hit = cache[key] { return hit }

        let box = BubblesFishView.box
        let content = ZStack {
            // Anything just outside the outline reads as outline on the 3D edge.
            Theme.ink
            BubblesFishView(paint: fish.paint, strokes: fish.strokes, outlineDone: fish.hasOutline,
                            ownOutline: fish.ownOutline ?? false,
                            mood: sad ? .sad : .normal, layer: .skin)
        }
        .frame(width: box.width, height: box.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        let image = renderer.cgImage

        if cache.count > 8 { cache.removeAll() }
        cache[key] = image
        return image
    }
}

// MARK: - Loading (once)

/// Loads Bubbles.usdz once and hands out copies, so the fish appears straight
/// away instead of loading for seconds every time a screen opens.
final class Fish3DLibrary {
    static let shared = Fish3DLibrary()
    private var template: Entity?
    private var loading: Task<Entity?, Never>?

    /// Things Blender exported that the app sets up itself.
    private static let unwanted = ["Camera", "Light", "env_light"]

    /// Call early (at app launch) so the model is ready by the time it's needed.
    func preload() {
        _ = loadTemplate()
    }

    func makeFish() async -> Entity? {
        guard let template = await loadTemplate().value else { return nil }
        return template.clone(recursive: true)
    }

    private func loadTemplate() -> Task<Entity?, Never> {
        if let loading { return loading }
        let task = Task { () -> Entity? in
            guard let model = try? await Entity(named: "Bubbles") else {
                print("AquaKind: couldn't load Bubbles.usdz")
                return nil
            }
            for name in Self.unwanted {
                model.findEntity(named: name)?.removeFromParent()
            }
            // Blender exports Z-up. If RealityKit kept it that way (the fish is
            // deeper than tall), stand it up: +Z → +Y, painted side towards us.
            let bounds = model.visualBounds(relativeTo: nil)
            if bounds.extents.z > bounds.extents.y {
                model.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
            }
            return model
        }
        loading = task
        return task
    }
}

// MARK: - SwiftUI view

/// A transparent 3D view with Bubbles swimming in it. Laid out like
/// `BubblesFishView`: 1 drawing unit = `scale` points, and the view's centre
/// is the centre of the drawing box, so it drops in where the 2D fish was.
struct Fish3DView: View {
    var fish: Fish
    var scale: CGFloat = 1
    var facingLeft = false
    var sad = false
    /// Change this to make Bubbles do a full 3D spin.
    var spin: Date = .distantPast

    /// Room around the fish so it can turn and spin without being cut off.
    static let viewSize = CGSize(width: 450, height: 375)

    var body: some View {
        Fish3DRepresentable(fish: fish, facingLeft: facingLeft, sad: sad, spin: spin)
            .frame(width: Self.viewSize.width * scale, height: Self.viewSize.height * scale)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(fish.isBlank ? "\(fish.name) the fish, still white" : "\(fish.name) the fish, in 3D")
    }
}

private struct Fish3DRepresentable: UIViewRepresentable {
    var fish: Fish
    var facingLeft: Bool
    var sad: Bool
    var spin: Date

    func makeCoordinator() -> Fish3DStage { Fish3DStage() }

    func makeUIView(context: Context) -> ARView {
        let view = Fish3DStage.makeARView()
        context.coordinator.install(in: view)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        let stage = context.coordinator
        stage.setShape(fish.bodyShape)
        stage.setSkin(for: fish, sad: sad)
        stage.face(left: facingLeft)
        stage.spin(at: spin)
    }
}

// MARK: - The 3D stage: camera, lights, fish

final class Fish3DStage {
    private let anchor = AnchorEntity(world: .zero)
    /// Turns the fish to face left/right and spins it.
    /// Turns the fish to face left/right and spins it (or orbits it in the viewer).
    private let pivot = Entity()
    /// A gentle left-right turn while swimming, so you see the fish is round.
    private let sway = Entity()
    /// Stretches the model into the shape the child picked.
    private let shaper = Entity()
    private var swayTask: Task<Void, Never>?
    private var fishEntity: Entity?

    private var skinKey: Int?
    private var pendingSkin: CGImage?
    private var facingLeft = false
    private var lastSpin = Date.distantPast
    private var spinTask: Task<Void, Never>?
    private var turntableTask: Task<Void, Never>?
    private var skinTask: Task<Void, Never>?
    private var applyTask: Task<Void, Never>?
    /// Pixels per drawing unit for this fish's skin. The mirror is tiny, so it uses fewer.
    var skinScale: CGFloat = FishSkin.pixelScale
    /// Meshes that wear the painting. Eyes, pupils and mouth keep their own colours.
    private static let skinParts: Set<String> = ["Fish_Body", "Fish_Tail", "Fish_FinTop", "Fish_FinBottom", "Fish_FinSide"]

    static func makeARView() -> ARView {
            #if targetEnvironment(simulator)
            let view = ARView(frame: .zero)
            #else
            let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
            #endif
            view.environment.background = .color(.clear)
            view.backgroundColor = .clear
            view.isOpaque = false
            view.isUserInteractionEnabled = false
            view.renderOptions.insert(.disableMotionBlur)
            return view
        }

        func install(in view: ARView, swaying: Bool = true) {
            view.scene.addAnchor(anchor)
            anchor.addChild(pivot)
            pivot.addChild(sway)
            sway.addChild(shaper)
            if swaying { startSway() }
        // Camera looking at the centre of the drawing box (SVG -30, -5), so the
        // view lines up with the 2D layout: 0.375 m fills the view's height.
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 30
        let height = Float(Fish3DView.viewSize.height) / 1000
        let distance = height / 2 / tan(Float(15).degreesToRadians)
        camera.position = [-0.030, 0.005, distance]
        anchor.addChild(camera)

        // A soft key light from the top-front and a gentle fill from below.
        let key = DirectionalLight()
        key.light.intensity = 2800
        key.look(at: .zero, from: [0.25, 0.5, 0.6], relativeTo: nil)
        anchor.addChild(key)
        let fill = DirectionalLight()
        fill.light.intensity = 1400
        fill.look(at: .zero, from: [-0.4, -0.25, 0.5], relativeTo: nil)
        anchor.addChild(fill)

        Task { await load() }
    }

    private func load() async {
        guard let model = await Fish3DLibrary.shared.makeFish() else { return }
        shaper.addChild(model)
        fishEntity = model

        // Play the Blender "Swim" animation on a loop.
        if let animated = Self.firstAnimated(in: model), let swim = animated.availableAnimations.first {
            animated.playAnimation(swim.repeat(), transitionDuration: 0.2)
        }
        if let pendingSkin {
            apply(pendingSkin)
            self.pendingSkin = nil
        }
    }

    // MARK: Skin and shape

    func setShape(_ shape: FishShape) {
        shaper.scale = shape.scale3D
    }

    func setSkin(for fish: Fish, sad: Bool) {
        let key = FishSkin.key(for: fish, sad: sad, scale: skinScale)
        guard key != skinKey else { return }
        let firstSkin = skinKey == nil
        skinKey = key
        skinTask?.cancel()
        let scale = skinScale
        skinTask = Task { [weak self] in
            // While colours are still changing, wait a moment, so a burst of
            // strokes paints the 3D fish once instead of many times.
            if !firstSkin { try? await Task.sleep(for: .milliseconds(120)) }
            guard let self, !Task.isCancelled,
                  let image = FishSkin.image(for: fish, sad: sad, scale: scale) else { return }
            if self.fishEntity == nil {
                self.pendingSkin = image
            } else {
                self.apply(image)
            }
        }
    }

    private func apply(_ image: CGImage) {
        applyTask?.cancel()
        applyTask = Task { [weak self] in
            // Building the texture off the main thread keeps painting smooth.
            guard let texture = try? await TextureResource(image: image, options: .init(semantic: .color)),
                  let self, !Task.isCancelled, let fishEntity = self.fishEntity else { return }
            var skin = PhysicallyBasedMaterial()
            skin.baseColor = .init(texture: .init(texture))
            skin.roughness = .init(floatLiteral: 0.55)
            skin.metallic = .init(floatLiteral: 0)
            // RealityKit merges the skinned parts into one mesh ("Fish_Rig").
            // Swap only the material slot that the body, tail and fins use;
            // eyes, pupils and mouth keep their own.
            Self.visit(fishEntity) { entity in
                guard var model = entity.components[ModelComponent.self] else { return }
                let slots = Self.skinSlots(in: model.mesh)
                guard !slots.isEmpty else { return }
                for slot in slots where slot < model.materials.count {
                    model.materials[slot] = skin
                }
                entity.components.set(model)
            }
        }
    }

     static func skinSlots(in mesh: MeshResource) -> Set<Int> {
        var slots = Set<Int>()
        for model in mesh.contents.models {
            for part in model.parts where skinParts.contains(part.id) {
                slots.insert(part.materialIndex)
            }
        }
        return slots
    }
    // MARK: Showing it's 3D

    /// Slowly turns the body about 25° each way and tilts it a little,
    /// so the light moves across the round body and you see its depth.
    private func startSway() {
        swayTask?.cancel()
        swayTask = Task { [weak self] in
            var side: Float = 1
            while !Task.isCancelled {
                guard let self else { return }
                var target = self.sway.transform
                target.rotation = simd_quatf(angle: side * 0.45, axis: [0, 1, 0])
                    * simd_quatf(angle: side * 0.08, axis: [1, 0, 0])
                self.sway.move(to: target, relativeTo: self.pivot, duration: 2.2, timingFunction: .easeInOut)
                side = -side
                try? await Task.sleep(for: .seconds(2.2))
            }
        }
    }
    /// Keeps turning all the way round, like a fish on a turntable
    /// (the Magic mirror in Aqua Art). A quarter turn at a time, because
    /// RealityKit always takes the short way round.
    func startTurntable(secondsPerTurn: Double = 6) {
        turntableTask?.cancel()
        let quarter = secondsPerTurn / 4
        turntableTask = Task { [weak self] in
            var step: Float = 0
            while !Task.isCancelled {
                guard let self else { return }
                step += 1
                self.turn(to: step * .pi / 2, duration: quarter, timing: .linear)
                try? await Task.sleep(for: .seconds(quarter))
            }
        }
    }

    /// Used by the 3D viewer: spin (yaw), tip (pitch) and zoom, set directly.
    func setOrbit(yaw: Float, pitch: Float, zoom: Float) {
        pivot.transform = Transform(
            scale: SIMD3(repeating: zoom),
            rotation: simd_quatf(angle: pitch, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0]),
            translation: .zero
        )
    }

    // MARK: Moves

    func face(left: Bool) {
        guard left != facingLeft else { return }
        facingLeft = left
        turn(to: baseYaw, duration: 0.35, timing: .easeInOut)
    }

    /// A full 360° spin, a quarter turn at a time (RealityKit always takes
    /// the short way round, so one big turn wouldn't spin at all).
    func spin(at date: Date) {
        // A spin can be scheduled for later; it starts once its time comes.
        let age = Date.now.timeIntervalSince(date)
        guard date > lastSpin, age >= 0, age < 2 else { return }
        lastSpin = date
        spinTask?.cancel()
        spinTask = Task { [weak self] in
            for quarter in 1...4 {
                guard let self, !Task.isCancelled else { return }
                self.turn(to: self.baseYaw + Float(quarter) * .pi / 2, duration: 0.24, timing: .linear)
                try? await Task.sleep(for: .seconds(0.24))
            }
        }
    }

    private var baseYaw: Float { facingLeft ? .pi : 0 }

    private func turn(to yaw: Float, duration: Double, timing: AnimationTimingFunction) {
        var target = pivot.transform
        target.rotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
        pivot.move(to: target, relativeTo: pivot.parent, duration: duration, timingFunction: timing)
    }

    // MARK: Helpers

     static func visit(_ entity: Entity, _ body: (Entity) -> Void) {
        body(entity)
        for child in entity.children { visit(child, body) }
    }

     static func firstAnimated(in entity: Entity) -> Entity? {
        if !entity.availableAnimations.isEmpty { return entity }
        for child in entity.children {
            if let found = firstAnimated(in: child) { return found }
        }
        return nil
    }
}

private extension Float {
    var degreesToRadians: Float { self * .pi / 180 }
}

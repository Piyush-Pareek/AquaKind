import Combine
import RealityKit
import SwiftUI

/// "Just watch" → see the whole aquarium as a real 3D tank on a table:
/// glass on all four sides, the child's sand, water, and their fish
/// swimming inside. Drag to turn it round (it keeps gliding a little when
/// you let go), drag up/down to look from above, pinch to come closer.
/// It starts straight on, not tilted.
struct TankOnTable: View {
    let fishes: [Fish]
    let look: TankLook
    /// Everything else in the tank (shown where the child put it).
    var plants: [Plant] = []
    var decor: [Decor] = []
    var art: [TankArt] = []
    var onClose: () -> Void

    @State private var stage: TankTableStage?
    @State private var lastDrag: CGSize = .zero
    @State private var lastPinch: CGFloat = 1

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0xFFF1DC), Color(hex: 0xF3D7B2)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if let stage {
                TankTableView(stage: stage)
                    .ignoresSafeArea()
                // The 3D view itself ignores touches, so a clear layer on top
                // catches the drag (turn) and the pinch (zoom).
                Color.white.opacity(0.001)
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                let d = CGSize(width: v.translation.width - lastDrag.width,
                                               height: v.translation.height - lastDrag.height)
                                lastDrag = v.translation
                                stage.drag(by: d)
                            }
                            .onEnded { v in
                                lastDrag = .zero
                                stage.release(velocity: v.velocity)
                            }
                    )
                    .simultaneousGesture(
                        MagnifyGesture()
                            .onChanged { v in
                                stage.zoom(by: v.magnification / lastPinch)
                                lastPinch = v.magnification
                            }
                            .onEnded { _ in lastPinch = 1 }
                    )
            }
            VStack {
                HStack {
                    Button("Back to the tank", action: onClose).buttonStyle(.chunky)
                    Spacer()
                    Text("Drag to turn it round · Pinch to zoom")
                        .font(Theme.font(16, .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(.white.opacity(0.85)))
                }
                Spacer()
                Button("Straight on") { stage?.resetView() }
                    .buttonStyle(.chunkySecondary)
            }
            .padding(24)
        }
        .transition(.opacity)
        .onAppear {
            if stage == nil { stage = TankTableStage(fishes: fishes, look: look, plants: plants, decor: decor, art: art) }
        }
        .onDisappear { stage?.stop() }
    }
}

private struct TankTableView: UIViewRepresentable {
    let stage: TankTableStage
    func makeUIView(context: Context) -> ARView { stage.view }
    func updateUIView(_ view: ARView, context: Context) {}
}

/// The RealityKit scene: room, table, glass tank, sand, water and fish, with
/// a camera that orbits smoothly round the tank.
@MainActor
final class TankTableStage {
    let view: ARView
    private let anchor = AnchorEntity(world: .zero)
    private let camera = PerspectiveCamera()
    private var update: (any Cancellable)?
    private var swimmers: [(entity: Entity, phase: Float, speed: Float, radius: SIMD2<Float>)] = []
    private var time: Float = 0

    /// Tank size (metres): width, height, depth.
    private let size: SIMD3<Float>
    private let round: Bool

    // Camera: where it's heading, where it is now, and the glide after a flick.
    private var yawTarget: Float = 0, yaw: Float = 0
    private var pitchTarget: Float = 0.22, pitch: Float = 0.22
    private var distanceTarget: Float = 1.9, distance: Float = 1.9
    private var spin: Float = 0
    private var dragging = false

    init(fishes: [Fish], look: TankLook, plants: [Plant] = [], decor: [Decor] = [], art: [TankArt] = []) {
        round = look.shape == .round
        // A bigger tank is also a little wider, front to back (look.depthScale).
        let wider = Float(look.depthScale)
        size = switch look.shape {
        // The bowl and the classic tank don't follow the length slider, so they
        // grow both ways as they get bigger.
        case .round: [0.62 * wider, 0.52, 0.62 * wider]
        case .classic: [0.62 * wider, 0.62, 0.38 * wider]
        // As long as the real aquarium (its length slider and bigger sizes).
        case .wide: [min(2.6, max(0.7, 0.95 * Float(look.homeTankWidth) / 2.76)), 0.46, 0.4 * wider]
        }
        #if targetEnvironment(simulator)
        view = ARView(frame: .zero)
        #else
        view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        #endif
        view.environment.background = .color(.clear)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isUserInteractionEnabled = false
        view.renderOptions.insert(.disableMotionBlur)
        view.scene.addAnchor(anchor)

        camera.camera.fieldOfViewInDegrees = 38
        anchor.addChild(camera)
        let key = DirectionalLight()
        key.light.intensity = 3000
        key.look(at: .zero, from: [0.6, 1.4, 1.2], relativeTo: nil)
        anchor.addChild(key)
        let fill = DirectionalLight()
        fill.light.intensity = 1300
        fill.look(at: .zero, from: [-1, 0.4, -0.8], relativeTo: nil)
        anchor.addChild(fill)

        buildTable()
        buildTank(sand: UIColor(look.sand.color))
        if let rock = look.starterRock { buildRock(rock) }
        addPieces(plants: plants, decor: decor.filter { $0.inTank && $0.kind != look.starterRock?.decor },
                  art: art.filter(\.inTank))
        Task { await addFish(fishes) }

        placeCamera()
        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            MainActor.assumeIsolated { self?.tick(Float(event.deltaTime)) }
        }
    }

    func stop() {
        update?.cancel()
        update = nil
    }

    // MARK: Gestures

    func drag(by d: CGSize) {
        dragging = true
        spin = 0
        yawTarget -= Float(d.width) * 0.009
        pitchTarget = min(1.2, max(-0.05, pitchTarget + Float(d.height) * 0.006))
    }

    func release(velocity: CGSize) {
        dragging = false
        // A flick keeps it turning, slowing down gently.
        spin = -Float(velocity.width) * 0.009 * 0.35
    }

    func zoom(by factor: CGFloat) {
        guard factor > 0 else { return }
        distanceTarget = min(3.2, max(1.05, distanceTarget / Float(factor)))
    }

    func resetView() {
        spin = 0
        // Turn back the short way round.
        let twoPi = Float.pi * 2
        yaw -= (yaw / twoPi).rounded() * twoPi
        yawTarget = 0
        pitchTarget = 0.22
        distanceTarget = 1.9
    }

    // MARK: Every frame

    private func tick(_ dt: Float) {
        guard dt > 0 else { return }
        time += dt
        if !dragging && abs(spin) > 0.001 {
            yawTarget += spin * dt
            spin *= exp(-2.2 * dt)
        }
        let k = min(1, dt * 9)
        yaw += (yawTarget - yaw) * k
        pitch += (pitchTarget - pitch) * k
        distance += (distanceTarget - distance) * k
        placeCamera()

        // Fish swim round the tank, each on its own loop, facing where they go.
        for s in swimmers {
            let a = time * s.speed + s.phase
            let x = s.radius.x * cos(a)
            let z = s.radius.y * sin(a)
            let y = size.y * (0.42 + 0.12 * sin(time * 0.7 + s.phase))
            s.entity.position = [x, y + tableTop, z]
            let dx = -s.radius.x * sin(a) * s.speed
            let dz = s.radius.y * cos(a) * s.speed
            s.entity.orientation = simd_quatf(angle: atan2(-dz, dx), axis: [0, 1, 0])
        }
    }

    private func placeCamera() {
        let target = SIMD3<Float>(0, tableTop + size.y * 0.45, 0)
        let offset = SIMD3<Float>(distance * cos(pitch) * sin(yaw), distance * sin(pitch), distance * cos(pitch) * cos(yaw))
        camera.look(at: target, from: target + offset, relativeTo: nil)
    }

    // MARK: Building

    private let tableTop: Float = 0
    private static let ink = UIColor(Theme.ink)

    private func box(_ w: Float, _ h: Float, _ d: Float, _ material: any RealityKit.Material, at p: SIMD3<Float>, radius: Float = 0) -> ModelEntity {
        let e = ModelEntity(mesh: .generateBox(width: w, height: h, depth: d, cornerRadius: radius), materials: [material])
        e.position = p
        anchor.addChild(e)
        return e
    }

    private func matte(_ color: UIColor, rough: Float = 0.8) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: color)
        m.roughness = .init(floatLiteral: rough)
        m.metallic = .init(floatLiteral: 0)
        return m
    }

    /// See-through glass and water. Unlit, so the lights don't turn the
    /// glass solid white.
    private func clear(_ color: UIColor, opacity: Float) -> UnlitMaterial {
        var m = UnlitMaterial(color: color)
        m.blending = .transparent(opacity: .init(floatLiteral: opacity))
        return m
    }

    private func buildTable() {
        let wood = matte(UIColor(red: 0.79, green: 0.54, blue: 0.36, alpha: 1))
        let dark = matte(UIColor(red: 0.66, green: 0.42, blue: 0.24, alpha: 1))
        let w = max(1.4, size.x + 0.6), d = max(0.7, size.z + 0.3)
        _ = box(w, 0.05, d, wood, at: [0, tableTop - 0.025, 0], radius: 0.015)
        for (sx, sz) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] as [(Float, Float)] {
            _ = box(0.06, 0.75, 0.06, dark, at: [sx * (w / 2 - 0.08), tableTop - 0.425, sz * (d / 2 - 0.08)])
        }
        // A floor far below, so the table stands somewhere.
        _ = box(6, 0.02, 6, matte(UIColor(red: 0.93, green: 0.84, blue: 0.72, alpha: 1)), at: [0, tableTop - 0.81, 0])
    }

    /// Water you can see: a lit, see-through blue (unlit water vanished
    /// against the pale room).
    private func waterMaterial() -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: UIColor(red: 0.22, green: 0.66, blue: 0.86, alpha: 1))
        m.roughness = .init(floatLiteral: 0.15)
        m.metallic = .init(floatLiteral: 0)
        m.blending = .transparent(opacity: .init(floatLiteral: 0.5))
        return m
    }

    /// Where the sand's top is (rocks sit right on it).
    private var sandTop: Float { round ? tableTop + 0.075 : tableTop + 0.07 }

    /// The rock the child picked when building the tank, sitting on the sand.
    private func buildRock(_ rock: StarterRock) {
        let stone = matte(UIColor(red: 0.55, green: 0.58, blue: 0.62, alpha: 1), rough: 0.9)
        let darker = matte(UIColor(red: 0.42, green: 0.45, blue: 0.5, alpha: 1), rough: 0.9)
        let scale: Float = round ? 0.8 : 1
        func stoneBall(_ r: Float, _ material: any RealityKit.Material, at x: Float, _ z: Float, squash: Float = 0.7) {
            let e = ModelEntity(mesh: .generateSphere(radius: r * scale), materials: [material])
            e.scale = [1, squash, 1]
            // Its bottom just sinks into the sand: no gap underneath.
            e.position = [x * scale, sandTop + r * scale * squash * 0.8, z * scale]
            anchor.addChild(e)
        }
        switch rock {
        case .pebbles:
            let spots: [(Float, Float, Float)] = [(-0.12, 0.05, 0.035), (-0.06, 0.1, 0.028), (0.02, 0.07, 0.04),
                                                  (0.09, 0.02, 0.03), (0.14, 0.09, 0.025), (-0.15, -0.05, 0.03)]
            for (i, s) in spots.enumerated() { stoneBall(s.2, i.isMultiple(of: 2) ? stone : darker, at: s.0, s.1) }
        case .bigRock:
            stoneBall(0.09, stone, at: 0.08, -0.02, squash: 0.85)
            stoneBall(0.05, darker, at: 0.17, 0.04)
        case .arch:
            // Two pillars and a top: something to swim through.
            let r: Float = 0.035 * scale
            for x in [-0.07, 0.07] as [Float] {
                let pillar = ModelEntity(mesh: .generateBox(width: r * 2, height: 0.12 * scale, depth: r * 2, cornerRadius: r * 0.9),
                                         materials: [stone])
                pillar.position = [x * scale, sandTop + 0.06 * scale - 0.005, -0.02]
                anchor.addChild(pillar)
            }
            let top = ModelEntity(mesh: .generateBox(width: 0.21 * scale, height: r * 1.8, depth: r * 2.2, cornerRadius: r * 0.8),
                                  materials: [darker])
            top.position = [0, sandTop + 0.12 * scale, -0.02]
            anchor.addChild(top)
        }
    }

    private func buildTank(sand: UIColor) {
        let w = size.x, h = size.y, d = size.z
        let water = waterMaterial()
        let glass = clear(UIColor(red: 0.85, green: 0.95, blue: 1, alpha: 1), opacity: 0.12)
        let inkLine = UnlitMaterial(color: Self.ink)
        let sandMat = matte(sand, rough: 1)

        if round {
            // A fishbowl: a glass ball with its top cut flat, water inside.
            // Sits ON the table (a slightly squashed ball, so the bottom is flat-ish).
            let r = w / 2
            let squash: Float = 0.86
            let centreY = tableTop + r * squash
            let bowl = ModelEntity(mesh: .generateSphere(radius: r), materials: [glass])
            bowl.position = [0, centreY, 0]
            bowl.scale = [1, squash, 1]
            anchor.addChild(bowl)
            // The water fills the bowl up to just under the rim.
            let inside = ModelEntity(mesh: .generateSphere(radius: r * 0.95), materials: [water])
            inside.position = [0, centreY - r * 0.06, 0]
            inside.scale = [1, squash * 0.88, 1]
            anchor.addChild(inside)
            // Sand: a low mound on the bottom, inside the glass.
            let sandDisc = ModelEntity(mesh: .generateCylinder(height: 0.07, radius: r * 0.72), materials: [sandMat])
            sandDisc.position = [0, tableTop + 0.04, 0]
            anchor.addChild(sandDisc)
            // The bowl's open top: a thin navy ring, and the water's surface just below it.
            let rimY = centreY + r * squash * 0.78
            let rimR = r * 0.62
            for k in 0..<36 {
                let a = Float(k) / 36 * 2 * .pi
                let bead = ModelEntity(mesh: .generateSphere(radius: 0.009), materials: [inkLine])
                bead.position = [cos(a) * rimR, rimY, sin(a) * rimR]
                anchor.addChild(bead)
            }
            let surface = ModelEntity(mesh: .generateCylinder(height: 0.004, radius: r * 0.8),
                                      materials: [clear(UIColor(red: 0.55, green: 0.88, blue: 0.95, alpha: 1), opacity: 0.6)])
            surface.position = [0, centreY + r * squash * 0.62, 0]
            anchor.addChild(surface)
            return
        }

        // Sand on the bottom, water filling most of the tank.
        _ = box(w - 0.02, 0.07, d - 0.02, sandMat, at: [0, tableTop + 0.035, 0])
        _ = box(w - 0.02, h * 0.82, d - 0.02, water, at: [0, tableTop + 0.07 + h * 0.41 - 0.035, 0])
        // Four glass walls and a glass bottom.
        let t: Float = 0.008
        _ = box(w, h, t, glass, at: [0, tableTop + h / 2, d / 2])
        _ = box(w, h, t, glass, at: [0, tableTop + h / 2, -d / 2])
        _ = box(t, h, d, glass, at: [w / 2, tableTop + h / 2, 0])
        _ = box(t, h, d, glass, at: [-w / 2, tableTop + h / 2, 0])
        // Navy edges, like the cartoon outline everywhere else in the game.
        let e: Float = 0.014
        for y in [tableTop + e / 2, tableTop + h] {
            _ = box(w + e, e, e, inkLine, at: [0, y, d / 2])
            _ = box(w + e, e, e, inkLine, at: [0, y, -d / 2])
            _ = box(e, e, d + e, inkLine, at: [w / 2, y, 0])
            _ = box(e, e, d + e, inkLine, at: [-w / 2, y, 0])
        }
        for (sx, sz) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] as [(Float, Float)] {
            _ = box(e, h, e, inkLine, at: [sx * w / 2, tableTop + h / 2, sz * d / 2])
        }
    }

    // MARK: Plants, decorations and drawings

    /// Everything the child put in the tank, as standing pictures that turn
    /// to face you, each where it is in the real aquarium (left or right,
    /// back or front).
    private func addPieces(plants: [Plant], decor: [Decor], art: [TankArt]) {
        let w = size.x, d = size.z
        func spot(_ x: CGFloat, _ y: CGFloat) -> SIMD3<Float> {
            let across = Float(x / Theme.designSize.width) * 2 - 1
            let depth = Float(min(1, max(0, (y - 660) / 160)))
            let r: Float = round ? 0.55 : 0.85
            return [across * w / 2 * r, tableTop + 0.07, (-0.7 + depth * 1.4) * d / 2]
        }
        for plant in plants {
            guard let piece = TankPictures.pieces(plants: [plant], decor: [], art: [], rock: nil).first else { continue }
            let p = PlantsLayer.placement(of: plant)
            card(piece.image, width: 0.1 * piece.weight * Float(p.scale), at: spot(p.x, p.y))
        }
        for item in decor {
            guard let piece = TankPictures.pieces(plants: [], decor: [item], art: [], rock: nil).first else { continue }
            let p = DecorLayer.placement(of: item)
            card(piece.image, width: 0.08 * piece.weight * Float(item.place?.scale ?? 1), at: spot(p.x, p.y))
        }
        for item in art {
            guard let piece = TankPictures.pieces(plants: [], decor: [], art: [item], rock: nil).first else { continue }
            let p = TankArtLayer.placement(of: item)
            card(piece.image, width: 0.1 * piece.weight * Float(p.scale), at: spot(p.x, p.y))
        }
    }

    /// A flat picture standing on the sand that always turns to face you.
    private func card(_ image: CGImage, width: Float, at base: SIMD3<Float>) {
        guard let texture = try? TextureResource(image: image, options: .init(semantic: .color)) else { return }
        var material = UnlitMaterial()
        material.color = .init(texture: .init(texture))
        material.blending = .transparent(opacity: .init(floatLiteral: 1))
        let height = min(size.y * 0.8, width * Float(image.height) / Float(image.width))
        let plane = ModelEntity(mesh: .generatePlane(width: height * Float(image.width) / Float(image.height), height: height),
                                materials: [material])
        plane.position = base + SIMD3(0, height / 2, 0)
        plane.components.set(BillboardComponent())
        anchor.addChild(plane)
    }

    private func addFish(_ fishes: [Fish]) async {
        for (i, fish) in fishes.prefix(8).enumerated() {
            // Every fish is its 2D picture on a flat card (the child's drawing,
            // or 2D Bubbles), at the size the child picked for it.
            guard let card = await FishCard.make(for: fish, length: min(size.x, size.z * 1.6) * 0.26 * Float(fish.sizeValue))
            else { continue }
            let holder = Entity()
            holder.addChild(card)
            anchor.addChild(holder)
            let reach = round ? SIMD2<Float>(size.x * 0.22, size.z * 0.22)
                : SIMD2<Float>(size.x * (0.32 - Float(i % 3) * 0.04), size.z * (0.26 - Float(i % 2) * 0.05))
            swimmers.append((holder, Float(i) * 1.7, (i.isMultiple(of: 2) ? 0.35 : -0.3) * (1 + Float(i) * 0.08), reach))
        }
    }
}

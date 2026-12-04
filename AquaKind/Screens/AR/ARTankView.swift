import ARKit
import Combine
import RealityKit
import SwiftUI

/// "My tank in my room": point the iPad at a table or the floor, tap, and a
/// little glass aquarium appears there with your own fish swimming inside.
/// Walk round it, look in from the side, then snap a photo for the Scrapbook.
struct ARTankView: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss

    @State private var controller = ARTankController()
    @State private var flashAt = Date.distantPast
    @State private var savedNote = false

    var body: some View {
        ZStack {
            #if targetEnvironment(simulator)
            notSupported
            #else
            if ARWorldTrackingConfiguration.isSupported {
                ARTankContainer(controller: controller, fishes: game.fishInTank,
                                plants: game.data.plants.filter(\.isInTank), decor: game.data.decor.filter(\.inTank),
                                art: game.data.art.filter(\.inTank), rock: game.data.tankLook.starterRock)
                    .ignoresSafeArea()
                    .onTapGesture(coordinateSpace: .local) { point in controller.place(at: point) }
            } else {
                notSupported
            }
            #endif

            VStack {
                HStack(spacing: 14) {
                    Button { dismiss() } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 56, height: 56)
                            .background(Circle().fill(Theme.cream))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back")
                    Text(controller.placed ? "Walk around your tank!" : "Point at a table or the floor, then tap")
                        .font(Theme.font(20, .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Theme.ink.opacity(0.75)))
                    Spacer()
                }
                Spacer()
                if controller.placed {
                    HStack(spacing: 16) {
                        Button { controller.reset() } label: {
                            Label("Move tank", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                        }
                        .buttonStyle(.chunkySecondary)
                        Button(action: snap) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 84, height: 84)
                                .background(Circle().fill(Theme.alertRed))
                                .overlay(Circle().strokeBorder(.white, lineWidth: Theme.outline))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Take a photo of your tank")
                    }
                }
                if savedNote {
                    Text("Saved in your Scrapbook!")
                        .font(Theme.font(18, .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Theme.leafDark))
                        .transition(.opacity)
                }
            }
            .padding(28)

            TimelineView(.animation) { timeline in
                let age = timeline.date.timeIntervalSince(flashAt)
                Color.white.opacity(age < 0.4 ? 0.9 * (1 - age / 0.4) : 0).ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .statusBarHidden()
        .onDisappear { controller.pause() }
    }

    private var notSupported: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("📱🐠").font(.system(size: 80))
                Text("Your tank in your room needs a real iPad").font(Theme.font(28))
                Text("The Simulator has no camera to see your room. On an iPad, point it at a table, tap, and your aquarium appears there!")
                    .font(Theme.font(18, .bold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
            }
            .foregroundStyle(Theme.ink)
            .padding(32)
            .chunkyCard(cornerRadius: 30, shadow: 8)
        }
    }

    private func snap() {
        SoundPlayer.shared.play(.camera)
        flashAt = .now
        controller.snapshot { image in
            guard let image, let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
            game.addPhoto(jpeg, title: "My tank in my room")
            withAnimation { savedNote = true }
            Task {
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { savedNote = false }
            }
        }
    }
}

/// Holds the AR view and the little tank in it.
@Observable
final class ARTankController {
    private(set) var placed = false

    @ObservationIgnored weak var view: ARView?
    @ObservationIgnored private var tank: AnchorEntity?
    @ObservationIgnored private var swimmers: [(entity: Entity, phase: Float, speed: Float, depth: Float)] = []
    @ObservationIgnored private var updates: Cancellable?
    @ObservationIgnored private var clock: Float = 0
    @ObservationIgnored var fishes: [Fish] = []
    @ObservationIgnored var plants: [Plant] = []
    @ObservationIgnored var decor: [Decor] = []
    @ObservationIgnored var art: [TankArt] = []
    @ObservationIgnored var rock: StarterRock?

    /// The tank's inside, in metres (a desk-sized tank).
    private let size = SIMD3<Float>(0.5, 0.3, 0.28)

    #if !targetEnvironment(simulator)
    func start(in view: ARView) {
        self.view = view
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        view.session.run(config)

        // Apple's coaching overlay shows the child how to find a table.
        let coaching = ARCoachingOverlayView()
        coaching.session = view.session
        coaching.goal = .horizontalPlane
        coaching.activatesAutomatically = true
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        coaching.frame = view.bounds
        view.addSubview(coaching)

        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.swim(dt: Float(min(event.deltaTime, 1.0 / 20)))
        }
    }

    func pause() {
        view?.session.pause()
    }
    #else
    func pause() {}
    #endif

    /// Puts the tank where the child tapped (on a table or the floor).
    func place(at point: CGPoint) {
        #if !targetEnvironment(simulator)
        guard !placed, let view,
              let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        let anchor = AnchorEntity(world: hit.worldTransform)
        build(in: anchor)
        view.scene.addAnchor(anchor)
        tank = anchor
        placed = true
        SoundPlayer.shared.play(.bubble)
        #endif
    }

    func reset() {
        tank?.removeFromParent()
        tank = nil
        swimmers = []
        placed = false
    }

    func snapshot(_ done: @escaping @MainActor (UIImage?) -> Void) {
        guard let view else {
            done(nil)
            return
        }
        view.snapshot(saveToHDR: false) { image in
            Task { @MainActor in done(image) }
        }
    }

    // MARK: Building the tank

    private func build(in anchor: AnchorEntity) {
        // Sand.
        let sand = ModelEntity(mesh: .generateBox(width: size.x, height: 0.02, depth: size.z),
                               materials: [SimpleMaterial(color: UIColor(red: 0.95, green: 0.85, blue: 0.55, alpha: 1), isMetallic: false)])
        sand.position = [0, 0.01, 0]
        anchor.addChild(sand)

        // Water (a soft blue) and the glass around it.
        var water = PhysicallyBasedMaterial()
        water.baseColor = .init(tint: UIColor(red: 0.35, green: 0.75, blue: 0.9, alpha: 1))
        water.blending = .transparent(opacity: .init(floatLiteral: 0.25))
        let waterBox = ModelEntity(mesh: .generateBox(width: size.x - 0.01, height: size.y - 0.04, depth: size.z - 0.01),
                                   materials: [water])
        waterBox.position = [0, 0.02 + (size.y - 0.04) / 2, 0]
        anchor.addChild(waterBox)

        var glass = PhysicallyBasedMaterial()
        glass.baseColor = .init(tint: .white)
        glass.roughness = .init(floatLiteral: 0.05)
        glass.blending = .transparent(opacity: .init(floatLiteral: 0.12))
        let glassBox = ModelEntity(mesh: .generateBox(width: size.x, height: size.y, depth: size.z, cornerRadius: 0.01),
                                   materials: [glass])
        glassBox.position = [0, size.y / 2, 0]
        anchor.addChild(glassBox)

        // A dark rim on top, like a real tank.
        let rim = ModelEntity(mesh: .generateBox(width: size.x + 0.01, height: 0.012, depth: size.z + 0.01),
                              materials: [SimpleMaterial(color: UIColor(red: 0.05, green: 0.22, blue: 0.33, alpha: 1), isMetallic: false)])
        rim.position = [0, size.y, 0]
        anchor.addChild(rim)

        // What's really in the child's tank, as little standing pictures:
        // their plants, decorations and the things they drew.
        let pieces = TankPictures.pieces(plants: plants, decor: decor, art: art, rock: rock)
        for (i, piece) in pieces.prefix(12).enumerated() {
            guard let texture = try? TextureResource(image: piece.image, options: .init(semantic: .color)) else { continue }
            var material = UnlitMaterial()
            material.color = .init(texture: .init(texture))
            material.blending = .transparent(opacity: .init(floatLiteral: 1))
            let w = 0.07 * piece.weight
            let h = w * Float(piece.image.height) / Float(max(1, piece.image.width))
            let card = ModelEntity(mesh: .generatePlane(width: w, height: h), materials: [material])
            let x = -size.x / 2 + 0.06 + Float(i % 4) * (size.x - 0.12) / 3
            let z = (i / 4) % 2 == 0 ? -size.z / 4 : size.z / 6
            card.position = [x, 0.02 + h / 2, z]
            card.components.set(BillboardComponent())
            anchor.addChild(card)
        }

        // The child's own fish.
        for (i, fish) in fishes.prefix(6).enumerated() {
            Task { await addFish(fish, index: i, to: anchor) }
        }
    }

    private func addFish(_ fish: Fish, index: Int, to anchor: AnchorEntity) async {
        // The fish's 2D picture on a flat card, at the size the child picked.
        guard let card = await FishCard.make(for: fish, length: size.x * 0.16 * Float(fish.sizeValue)) else { return }
        let holder = Entity()
        holder.addChild(card)
        anchor.addChild(holder)
        swimmers.append((holder, Float(index) * 1.3, fish.traits.swim.speed * 3, Float.random(in: -0.08...0.08)))
    }

    // MARK: Swimming (gentle loops inside the glass)

    private func swim(dt: Float) {
        guard placed else { return }
        clock += dt
        for fish in swimmers {
            let t = clock * fish.speed + fish.phase
            let x = sin(t) * (size.x / 2 - 0.06)
            let z = fish.depth + sin(t * 2) * 0.03
            let y = 0.08 + (size.y - 0.14) * (0.5 + 0.4 * sin(t * 0.7 + fish.phase))
            fish.entity.position = [x, y, z]
            // Face the way it's going (left or right along the loop).
            let heading: Float = cos(t) >= 0 ? 0 : .pi
            fish.entity.orientation = simd_quatf(angle: heading, axis: [0, 1, 0])
        }
    }
}

#if !targetEnvironment(simulator)
/// The AR camera view.
private struct ARTankContainer: UIViewRepresentable {
    let controller: ARTankController
    var fishes: [Fish]
    var plants: [Plant]
    var decor: [Decor]
    var art: [TankArt]
    var rock: StarterRock?

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        controller.fishes = fishes
        controller.plants = plants
        controller.decor = decor
        controller.art = art
        controller.rock = rock
        controller.start(in: view)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {}
}
#endif

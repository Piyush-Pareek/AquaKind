import Combine
import RealityKit
import SwiftUI

/// Put on your diving suit and swim INSIDE your own aquarium. Left thumb:
/// swim. Drag anywhere: look around. Your plants and decorations stand
/// around you, and your fish swim up to see who's visiting. Tap a fish and
/// it spins for you; wave and everyone comes close. Feeding is like real
/// fish: tap the food pouch in your glove and a pinch of flakes drifts out.
/// Fish that trust you nibble right at your glove; shy fish wait until the
/// flakes drift away from you, and come closer when you hold still.
struct DiveView: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss

    @State private var controls = DiveControls()
    @GestureState private var lastLook: CGSize?
    @State private var bubbles: [TapBubble] = []
    @State private var lastBreath = Date.distantPast
    @State private var started = Date.now
    /// The shrinking door, the suit and the jump play first.
    /// The suit-up screen before the dive. Off: the child asked to jump
    /// straight into the aquarium (DiveIntro is kept, unused, in case).
    @State private var showIntro = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                DiveARView(fishes: game.fishInTank, plants: game.data.plants.filter(\.isInTank),
                           decor: game.data.decor.filter(\.inTank), art: game.data.art.filter(\.inTank),
                           look: game.data.tankLook,
                           trust: Dictionary(uniqueKeysWithValues: game.fishInTank.map { ($0.id, game.trust(of: $0.id)) }),
                           controls: controls) { id in game.raiseTrust([id], by: 2) }
                    .ignoresSafeArea()
                // Touch layer: drag to look around, tap a fish.
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(lookGesture)
                    .simultaneousGesture(SpatialTapGesture().onEnded { value in controls.tap = value.location })

                // Things that move every frame: speech and breath bubbles.
                TimelineView(.animation) { timeline in
                    let now = timeline.date
                    ZStack {
                        ForEach(controls.lines.filter { $0.value.until > now }.map(\.key), id: \.self) { id in
                            if let line = controls.lines[id] {
                                SpeechBubble(text: line.text, fontSize: 18)
                                    .fixedSize()
                                    .position(x: line.point.x, y: line.point.y - 70)
                            }
                        }
                        DiveBubbles(bubbles: bubbles, now: now)
                    }
                    .onChange(of: Int(now.timeIntervalSince(started) * 2)) { _, _ in breathe(size: geo.size) }
                }
                .allowsHitTesting(false)

                // The diving mask.
                DiveMask()
                    .allowsHitTesting(false)
                    .ignoresSafeArea()

                if !showIntro {
                    hud
                    // A plain Food button (the pinch-the-pouch glove was hard to understand).
                    Button(action: pinchFood) {
                        Label(controls.pinchesLeft > 0 ? "Food (\(controls.pinchesLeft))" : "Food: all gone",
                              systemImage: "takeoutbag.and.cup.and.straw.fill")
                    }
                    .buttonStyle(.chunky)
                    .disabled(controls.pinchesLeft == 0)
                    .guideTarget("diveFood")
                        .position(x: geo.size.width * 0.64, y: geo.size.height - 92)
                        .ignoresSafeArea()
                }

                if showIntro {
                    DiveIntro(fishName: game.bubbles?.name ?? "Bubbles") {
                        withAnimation(.easeInOut(duration: 0.5)) { showIntro = false }
                        SoundPlayer.shared.play(.bubble)
                        showTip("Tap the food pouch in your glove to feed")
                    }
                    .transition(.opacity)
                }
            }
        }
        .statusBarHidden()
        // Straight in: a splash, and the first tip (what the suit screen used to do at the end).
        .onAppear {
            guard !showIntro else { return }
            SoundPlayer.shared.play(.bubble)
            // The first time, the guide explains every button: no second tip on top.
            if UserDefaults.standard.bool(forKey: FeatureIntro.dive.key) {
                showTip("Tap Food to feed your fish")
            }
        }
    }

    // MARK: Controls

    /// Drag to look around. The last finger position resets by itself, so a
    /// cancelled drag never makes the view jump.
    private var lookGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($lastLook) { value, state, _ in
                let previous = state ?? .zero
                controls.look = CGSize(width: controls.look.width + value.translation.width - previous.width,
                                       height: controls.look.height + value.translation.height - previous.height)
                state = value.translation
            }
    }

    private var hud: some View {
        ZStack {
            HStack(spacing: 14) {
                Button { dismiss() } label: {
                    Label("Swim out", systemImage: "arrow.up.to.line")
                }
                .buttonStyle(.chunky)
                Text("Diving in \(game.childName)'s tank")
                    .font(Theme.font(22))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.ink, radius: 0, x: 2, y: 2)
                Spacer()
                Text("Drag to look · Joystick to swim · Tap a fish")
                    .font(Theme.font(15, .bold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 40)
            .padding(.horizontal, 60)

            if let tip = controls.tip {
                Text(tip)
                    .font(Theme.font(18, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(Capsule().fill(Theme.cream.opacity(0.92)))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 104)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .id(tip)
                    .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 18) {
                Button {
                    controls.wave = true
                    SoundPlayer.shared.play(.bubble)
                } label: { Label("Wave", systemImage: "hand.wave.fill") }
                    .buttonStyle(.chunkySecondary)
                    .guideTarget("diveWave")
                Joystick(value: Binding(get: { controls.move }, set: { controls.move = $0 }))
                    .guideTarget("diveJoystick")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(.leading, 70)
            .padding(.bottom, 60)

            VStack(spacing: 14) {
                HoldButton(systemImage: "arrow.up", label: "Swim up") { controls.rise = $0 ? 1 : 0 }
                HoldButton(systemImage: "arrow.down", label: "Swim down") { controls.rise = $0 ? -1 : 0 }
            }
            .guideTarget("diveUpDown")
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, 70)
            .padding(.bottom, 60)
        }
        .animation(.spring(duration: 0.4), value: controls.tip)
    }

    /// One pinch of flakes from the pouch. A pouch holds a few pinches:
    /// fish have tiny tummies, so the dive teaches not to overfeed.
    private func pinchFood() {
        guard controls.pinchesLeft > 0 else {
            showTip("No more food today. Little tummies are full!")
            return
        }
        controls.pinchesLeft -= 1
        controls.pinches += 1
        controls.pinch = true
        SoundPlayer.shared.play(.shake, volume: 0.6)
        if controls.pinchesLeft == 0 {
            showTip("That's enough food for today. Look how happy they are!")
        } else if controls.pinches == 1 {
            showTip("Here comes the food! Watch everyone swim over.")
        }
    }

    /// A tip at the top that goes away by itself.
    private func showTip(_ text: String) {
        controls.tip = text
        Task {
            try? await Task.sleep(for: .seconds(5))
            if controls.tip == text { controls.tip = nil }
        }
    }

    /// A breath every few seconds: bubbles rise past the mask.
    private func breathe(size: CGSize) {
        let now = Date.now
        guard now.timeIntervalSince(lastBreath) > 3.2 else { return }
        lastBreath = now
        bubbles.removeAll { now.timeIntervalSince($0.born) > $0.life }
        for i in 0..<6 {
            bubbles.append(TapBubble(origin: CGPoint(x: size.width * 0.5 + CGFloat.random(in: -60...60), y: size.height * 0.95),
                                     born: now.addingTimeInterval(Double(i) * 0.12), radius: CGFloat.random(in: 6...14),
                                     drift: CGFloat.random(in: -20...20), rise: size.height * 0.9, life: 2.2))
        }
        SoundPlayer.shared.play(.bubble, volume: 0.25)
    }
}

/// What the child is doing, read by the 3D scene every frame.
@Observable
final class DiveControls {
    /// Joystick: x = sideways, y = forwards (-1…1).
    var move: CGVector = .zero
    /// Up/down buttons.
    var rise: Float = 0
    /// How far the finger dragged since last frame (look around).
    @ObservationIgnored var look: CGSize = .zero
    @ObservationIgnored var tap: CGPoint?
    @ObservationIgnored var wave = false
    /// Release a pinch of flakes at the glove (read once by the scene).
    @ObservationIgnored var pinch = false
    /// Pinches left in the food pouch, and how many were used (for the glove's squeeze).
    var pinchesLeft = DiveControls.pouchSize
    var pinches = 0
    static let pouchSize = 6
    /// A short tip at the top of the screen.
    var tip: String?

    struct Line {
        var text: String
        var point: CGPoint
        var until: Date
    }

    /// Speech next to fish (nil key = the narrator, at the top).
    var lines: [Fish.ID: Line] = [:]

    func say(_ id: Fish.ID?, _ text: String, at point: CGPoint = CGPoint(x: 600, y: 200)) {
        guard let id else { return }
        lines[id] = Line(text: text, point: point, until: .now.addingTimeInterval(2.6))
    }
}

// MARK: - The 3D scene

private struct DiveARView: UIViewRepresentable {
    var fishes: [Fish]
    var plants: [Plant]
    var decor: [Decor]
    /// What the child made in Aqua Art (drawn plants and decorations).
    var art: [TankArt]
    /// The child's sand and rock, so the dive is in THEIR tank.
    var look: TankLook
    var trust: [Fish.ID: Int]
    var controls: DiveControls
    /// A fish ate a flake (it trusts you a bit more).
    var onAte: (Fish.ID) -> Void

    func makeCoordinator() -> DiveStage { DiveStage(controls: controls, trust: trust, onAte: onAte) }

    func makeUIView(context: Context) -> ARView {
        #if targetEnvironment(simulator)
        let view = ARView(frame: .zero)
        #else
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        #endif
        view.isUserInteractionEnabled = false
        view.renderOptions.insert(.disableMotionBlur)
        let water = UIColor(red: 0.20, green: 0.62, blue: 0.78, alpha: 1)
        view.environment.background = .color(water)
        // Speed: the dive fills the screen, so it needn't be see-through (a
        // see-through 3D view gets blended with everything every frame), and
        // it needs none of the camera effects.
        view.isOpaque = true
        view.backgroundColor = water
        view.renderOptions.formUnion([.disableHDR, .disableDepthOfField, .disableCameraGrain,
                                      .disableGroundingShadows, .disableMotionBlur])
        context.coordinator.install(in: view, fishes: fishes, plants: plants, decor: decor, art: art, look: look)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {}
}

private final class DiveFish {
    let fish: Fish
    let root = Entity()
    var position: SIMD3<Float>
    var velocity: SIMD3<Float> = .zero
    var target: SIMD3<Float>
    var nextTarget: Double = 0
    var yaw: Float = 0
    var spinStart: Double = -10
    var comeUntil: Double = 0
    /// After a bite the fish darts back a little before the next one.
    var retreatUntil: Double = 0
    /// Flakes eaten this dive (a fish is full after a few).
    var eaten = 0
    var saidShy = false

    init(fish: Fish, position: SIMD3<Float>) {
        self.fish = fish
        self.position = position
        target = position
    }
}

/// One food flake: it drifts out of the pouch, wobbles, sinks slowly and
/// settles on the sand.
private final class DriftFlake {
    let entity: ModelEntity
    var velocity: SIMD3<Float>
    var age: Float = 0
    let seed = Float.random(in: 0...10)
    var landed = false

    init(entity: ModelEntity, velocity: SIMD3<Float>) {
        self.entity = entity
        self.velocity = velocity
    }

    var position: SIMD3<Float> { entity.position }
}

private final class DiveStage {
    private let controls: DiveControls
    private var trust: [Fish.ID: Int]
    private let onAte: (Fish.ID) -> Void
    /// Last time the diver swam or looked around (shy fish like you still).
    private var lastMoved: Double = 0
    private weak var view: ARView?
    private let anchor = AnchorEntity(world: .zero)
    private let camera = PerspectiveCamera()
    private var fish: [DiveFish] = []
    private var specks: [ModelEntity] = []
    private var flakes: [DriftFlake] = []
    private var updates: Cancellable?
    private var clock: Double = 0

    private var diver = SIMD3<Float>(0, 0.05, 0.9)
    private var yaw: Float = 0
    private var pitch: Float = 0

    /// The inside of the tank.
    /// The inside of the tank. Its length follows the child's real aquarium
    /// (set in `install`), so a longer tank is a longer dive.
    private var bounds = (x: Float(1.4), yMin: Float(-0.32), yMax: Float(0.5), zMin: Float(-1.6), zMax: Float(1.0))

    init(controls: DiveControls, trust: [Fish.ID: Int], onAte: @escaping (Fish.ID) -> Void) {
        self.controls = controls
        self.trust = trust
        self.onAte = onAte
    }

    func install(in view: ARView, fishes: [Fish], plants: [Plant], decor: [Decor], art: [TankArt], look: TankLook) {
        self.view = view
        view.scene.addAnchor(anchor)
        camera.camera.fieldOfViewInDegrees = 70
        anchor.addChild(camera)

        let sun = DirectionalLight()
        sun.light.intensity = 3000
        sun.look(at: .zero, from: [0.3, 2, 0.5], relativeTo: nil)
        anchor.addChild(sun)
        let fill = DirectionalLight()
        fill.light.intensity = 1200
        fill.look(at: .zero, from: [-0.5, 0.3, 1.5], relativeTo: nil)
        anchor.addChild(fill)

        // As long as the real aquarium (about 0.42 m of dive per screen of tank).
        bounds.x = max(0.9, Float(look.homeTankWidth) * 0.42)
        buildTank(sand: UIColor(look.sand.color))
        // Only what's really in the child's tank, each where the child put
        // it in the real aquarium: left or right, back or front.
        for p in plants { addPlant(p) }
        for d in decor where d.kind != look.starterRock?.decor { addDecor(d) }
        // …and the plants and decorations they drew in Aqua Art.
        for item in art {
            guard let piece = TankPictures.pieces(plants: [], decor: [], art: [item], rock: nil).first else { continue }
            let place = TankArtLayer.placement(of: item)
            addCard(piece.image, width: 0.3 * piece.weight * Float(place.scale), at: floorPoint(x: place.x, y: place.y))
        }
        if let rock = look.starterRock { addRock(rock) }
        for f in fishes { Task { await addFish(f) } }

        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.step(dt: Float(min(event.deltaTime, 1.0 / 20)))
        }
    }

    // MARK: Building the tank

    private func buildTank(sand sandColor: UIColor) {
        // Sand, in the colour the child picked.
        let sand = ModelEntity(mesh: .generatePlane(width: bounds.x * 2 + 0.6, depth: 3.2),
                               materials: [SimpleMaterial(color: sandColor, isMetallic: false)])
        sand.position = [0, bounds.yMin - 0.05, -0.3]
        anchor.addChild(sand)
        // The back glass and the side glass (a slightly deeper blue).
        let wallMaterial = UnlitMaterial(color: UIColor(red: 0.16, green: 0.5, blue: 0.68, alpha: 1))
        let back = ModelEntity(mesh: .generatePlane(width: bounds.x * 2 + 0.6, height: 1.2), materials: [wallMaterial])
        back.position = [0, 0.1, bounds.zMin - 0.2]
        anchor.addChild(back)
        for side: Float in [-1, 1] {
            let wall = ModelEntity(mesh: .generatePlane(width: 3.2, height: 1.2), materials: [wallMaterial])
            wall.position = [side * (bounds.x + 0.25), 0.1, -0.3]
            wall.orientation = simd_quatf(angle: -side * .pi / 2, axis: [0, 1, 0])
            anchor.addChild(wall)
        }
        // Tiny specks floating in the water: you can feel yourself moving.
        for _ in 0..<40 {
            let speck = ModelEntity(mesh: .generateSphere(radius: 0.004),
                                    materials: [UnlitMaterial(color: UIColor.white.withAlphaComponent(0.7))])
            speck.position = [Float.random(in: -bounds.x...bounds.x), Float.random(in: bounds.yMin...bounds.yMax), Float.random(in: -1.7...1.1)]
            anchor.addChild(speck)
            specks.append(speck)
        }
    }

    /// A flat picture standing in the tank that always turns to face you.
    private func addCard(_ image: CGImage, width: Float, at position: SIMD3<Float>) {
        guard let texture = try? TextureResource(image: image, options: .init(semantic: .color)) else { return }
        var material = UnlitMaterial()
        material.color = .init(texture: .init(texture))
        material.blending = .transparent(opacity: .init(floatLiteral: 1))
        let height = width * Float(image.height) / Float(image.width)
        let card = ModelEntity(mesh: .generatePlane(width: width, height: height), materials: [material])
        card.position = position + SIMD3(0, height / 2, 0)
        card.components.set(BillboardComponent())
        anchor.addChild(card)
    }

    /// Where something on the real tank's floor stands in the dive: the
    /// design space's left–right becomes left–right, and its row (back at the
    /// top of the sand, front at the bottom) becomes far or near.
    private func floorPoint(x: CGFloat, y: CGFloat) -> SIMD3<Float> {
        let across = Float(x / Theme.designSize.width) * 2 - 1
        let depth = Float(min(1, max(0, (y - 660) / 160)))
        return [across * bounds.x * 0.92, bounds.yMin - 0.05, -1.35 + depth * 1.05]
    }

    private func addPlant(_ plant: Plant) {
        let renderer = ImageRenderer(content: PlantView(kind: plant.kind, paint: plant.paint, scale: 0.6)
            .frame(width: 210, height: 336))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return }
        let place = PlantsLayer.placement(of: plant)
        addCard(image, width: (plant.kind == .grassTuft ? 0.28 : 0.4) * Float(place.scale), at: floorPoint(x: place.x, y: place.y))
    }

    /// The rock from the build screen, standing in the middle of the sand.
    private func addRock(_ rock: StarterRock) {
        let renderer = ImageRenderer(content: RockArt(kind: rock).frame(width: 260, height: 110))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return }
        addCard(image, width: 0.9, at: [0, bounds.yMin - 0.05, -0.9])
    }

    private func emojiImage(_ emoji: String) -> CGImage? {
        let renderer = ImageRenderer(content: Text(emoji).font(.system(size: 160)))
        renderer.scale = 2
        return renderer.cgImage
    }

    private func addDecor(_ item: Decor) {
        guard let image = emojiImage(item.kind.emoji) else { return }
        let place = DecorLayer.placement(of: item)
        let scale = Float(item.place?.scale ?? 1)
        addCard(image, width: (0.14 * Float(item.kind.space) + 0.1) * scale, at: floorPoint(x: place.x, y: place.y))
    }

    private func addFish(_ f: Fish) async {
        // The fish's 2D picture on a flat card, fish-sized next to you.
        guard let card = await FishCard.make(for: f, length: Float(0.13 * f.sizeValue)) else { return }
        let start = SIMD3<Float>(Float.random(in: -1...1), Float.random(in: -0.1...0.3), Float.random(in: -1.2...0.2))
        let actor = DiveFish(fish: f, position: start)
        actor.root.addChild(card)
        anchor.addChild(actor.root)
        fish.append(actor)
    }

    // MARK: Every frame

    private func step(dt: Float) {
        guard dt > 0 else { return }
        clock += Double(dt)
        moveDiver(dt: dt)
        handleActions()
        for f in fish { swim(f, dt: dt) }
        for (i, speck) in specks.enumerated() {
            speck.position.y += sin(Float(clock) * 0.5 + Float(i)) * 0.002 * dt * 10
        }
        driftFlakes(dt: dt)
    }

    /// Flakes spread out, slow down, wobble and sink; on the sand they stay
    /// a while and then dissolve.
    private func driftFlakes(dt: Float) {
        let floor = bounds.yMin - 0.045
        for flake in flakes {
            flake.age += dt
            guard !flake.landed else { continue }
            flake.velocity.x *= max(0, 1 - dt * 0.9)
            flake.velocity.z *= max(0, 1 - dt * 0.9)
            let sink: Float = -0.022
            let ease: Float = min(1, dt * 1.5)
            flake.velocity.y += (sink - flake.velocity.y) * ease
            let wobble = SIMD3<Float>(sin(flake.age * 2.6 + flake.seed), 0, cos(flake.age * 2.1 + flake.seed)) * 0.012
            var p = flake.entity.position + (flake.velocity + wobble) * dt
            if p.y <= floor { p.y = floor; flake.landed = true }
            flake.entity.position = p
            flake.entity.orientation = simd_quatf(angle: flake.age * 1.8 + flake.seed, axis: simd_normalize([0.3, 1, 0.5]))
        }
        flakes.removeAll { flake in
            guard flake.age > 30 else { return false }
            flake.entity.removeFromParent()
            return true
        }
    }

    private func moveDiver(dt: Float) {
        let look = controls.look
        controls.look = .zero
        yaw -= Float(look.width) * 0.006
        pitch = max(-0.9, min(0.9, pitch - Float(look.height) * 0.005))
        // Not looking around: the view slowly levels out again.
        if look == .zero { pitch *= max(0, 1 - dt * 0.6) }

        let forward = SIMD3<Float>(-sin(yaw), 0, -cos(yaw))
        let right = SIMD3<Float>(cos(yaw), 0, -sin(yaw))
        let move = controls.move
        if hypot(move.dx, move.dy) > 0.15 || controls.rise != 0 || abs(look.width) + abs(look.height) > 2 { lastMoved = clock }
        var velocity = forward * Float(-move.dy) * 0.55 + right * Float(move.dx) * 0.45
        velocity.y += controls.rise * 0.35
        diver += velocity * dt
        diver.x = max(-bounds.x, min(bounds.x, diver.x))
        diver.y = max(bounds.yMin + 0.05, min(bounds.yMax, diver.y))
        diver.z = max(bounds.zMin + 0.1, min(bounds.zMax, diver.z))

        camera.position = diver
        camera.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: pitch, axis: [1, 0, 0])
    }

    private var inFront: SIMD3<Float> {
        let forward = SIMD3<Float>(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
        return diver + forward * 0.45
    }

    /// Where the pouch is: your glove, low and to the right in front of the mask.
    private var glovePoint: SIMD3<Float> {
        let forward = SIMD3<Float>(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
        let right = SIMD3<Float>(cos(yaw), 0, -sin(yaw))
        return diver + forward * 0.34 + right * 0.1 + SIMD3(0, -0.1, 0)
    }

    private static let flakeColours: [UIColor] = [
        UIColor(red: 0.95, green: 0.55, blue: 0.25, alpha: 1), UIColor(red: 0.85, green: 0.3, blue: 0.25, alpha: 1),
        UIColor(red: 0.98, green: 0.8, blue: 0.35, alpha: 1), UIColor(red: 0.55, green: 0.7, blue: 0.3, alpha: 1),
    ]

    /// How close this fish dares to come to you right now.
    private func keepAway(_ f: DiveFish) -> Float {
        let t = trust[f.fish.id] ?? GameRules.startTrust(f.fish)
        if t >= GameRules.gloveTrust { return 0.08 }
        let still = clock - lastMoved > 2
        if t >= 25 { return still ? 0.4 : 0.6 }
        return still ? 0.55 : 0.8
    }

    private func handleActions() {
        if controls.pinch {
            controls.pinch = false
            let forward = SIMD3<Float>(-sin(yaw), 0, -cos(yaw))
            // Out in front (where even shy fish dare to come), a flake or two
            // for every fish.
            let drop = diver + forward * 0.85 + SIMD3(0, 0.12, 0)
            for i in 0..<max(6, fish.count * 2) {
                let flake = ModelEntity(mesh: .generateBox(size: [0.011, 0.0018, 0.008], cornerRadius: 0.0008),
                                        materials: [SimpleMaterial(color: Self.flakeColours[i % Self.flakeColours.count], isMetallic: false)])
                flake.position = drop + SIMD3(Float.random(in: -0.18...0.18), Float.random(in: -0.04...0.04), Float.random(in: -0.18...0.18))
                anchor.addChild(flake)
                let spread = SIMD3<Float>(Float.random(in: -0.07...0.07), Float.random(in: 0.01...0.04), Float.random(in: -0.07...0.07))
                flakes.append(DriftFlake(entity: flake, velocity: forward * 0.03 + spread))
            }
            // Everyone notices: food smells good from far away.
            for f in fish where f.eaten < 3 { f.comeUntil = 0; f.nextTarget = 0 }
        }
        if controls.wave {
            controls.wave = false
            for (i, f) in fish.enumerated() {
                let side = Float(i) - Float(fish.count - 1) / 2
                let right = SIMD3<Float>(cos(yaw), 0, -sin(yaw))
                f.target = inFront + right * side * 0.16 + SIMD3(0, Float(i % 2) * 0.06, 0)
                f.comeUntil = clock + 7
                f.nextTarget = clock + 7
            }
            if let first = fish.first { say(first, "Hi! You're in our tank!") }
        }
        if let tap = controls.tap {
            controls.tap = nil
            guard let view else { return }
            var best: (DiveFish, CGFloat)?
            for f in fish {
                guard let p = view.project(f.root.position(relativeTo: nil)) else { continue }
                let d = hypot(p.x - tap.x, p.y - tap.y)
                if d < 120, d < (best?.1 ?? .infinity) { best = (f, d) }
            }
            if let f = best?.0 {
                f.spinStart = clock
                say(f, FishTalk.petted(f.fish.traits))
                SoundPlayer.shared.play(.whoosh, volume: 0.5)
            }
        }
    }

    private func say(_ f: DiveFish, _ text: String) {
        guard let p = view?.project(f.root.position(relativeTo: nil)) else { return }
        controls.say(f.fish.id, text, at: p)
    }

    private func swim(_ f: DiveFish, dt: Float) {
        let traits = f.fish.traits
        let away = keepAway(f)
        let hungry = f.eaten < 3
        // Food first: the nearest flake this fish dares to take. Shy fish only
        // take flakes that have drifted away from you; floating flakes beat
        // ones on the sand.
        let reachable = hungry ? flakes.filter { simd_distance($0.position, diver) > away * 0.6 } : []
        let nearest = reachable.min { a, b in
            simd_distance(a.position, f.position) + (a.landed ? 0.3 : 0) < simd_distance(b.position, f.position) + (b.landed ? 0.3 : 0)
        }
        if clock < f.retreatUntil {
            // Darting back after a bite.
        } else if let flake = nearest {
            f.target = flake.position
            if simd_distance(flake.position, f.position) < 0.045 {
                flake.entity.removeFromParent()
                flakes.removeAll { $0 === flake }
                f.eaten += 1
                SoundPlayer.shared.play(.chomp, volume: 0.5)
                let nearGlove = simd_distance(flake.position, glovePoint) < 0.15
                // Nibble and dart back, like real fish.
                let back = f.position - diver
                let len = simd_length(back)
                f.target = f.position + (len > 0.001 ? back / len : SIMD3(0, 0, -1)) * (away > 0.1 ? 0.3 : 0.12)
                f.retreatUntil = clock + (away > 0.1 ? 1.4 : 0.5)
                if f.eaten <= 2 {
                    onAte(f.fish.id)
                    trust[f.fish.id] = min(100, (trust[f.fish.id] ?? GameRules.startTrust(f.fish)) + 2)
                }
                if f.eaten == 3 {
                    say(f, "I'm full! Thank you!")
                } else if nearGlove {
                    say(f, ["Yum! Right from your glove!", "Nibble nibble!", "Thank you, diver!"].randomElement()!)
                } else if Int.random(in: 0..<2) == 0 {
                    say(f, FishTalk.yum.randomElement()!)
                }
            }
        } else if hungry, away > 0.1, flakes.contains(where: { simd_distance($0.position, diver) <= away * 0.6 }) {
            // Shy: food is too close to you. Wait nearby and watch.
            let side = f.position - diver
            let len = simd_length(side)
            f.target = diver + (len > 0.001 ? side / len : SIMD3(0, 0, -1)) * (away + 0.12)
            if !f.saidShy {
                f.saidShy = true
                say(f, ["I'm a bit shy…", "Is it safe?", "You're so big!"].randomElement()!)
            }
        } else if clock > f.nextTarget && clock > f.comeUntil {
            // Curious and playful fish come to look at the diver.
            if traits.comesToLook && Bool.random() {
                f.target = inFront + SIMD3(Float.random(in: -0.2...0.2), Float.random(in: -0.1...0.1), 0)
                if Int.random(in: 0..<3) == 0 { say(f, ["Who's that?", "Nice mask!", "Hello, diver!"].randomElement()!) }
            } else {
                f.target = SIMD3(Float.random(in: -bounds.x...bounds.x), Float.random(in: bounds.yMin...bounds.yMax),
                                 Float.random(in: bounds.zMin...bounds.zMax))
            }
            f.nextTarget = clock + Double.random(in: 4...8)
        }

        let to = f.target - f.position
        let distance = simd_length(to)
        var desired = SIMD3<Float>.zero
        if distance > 0.01 {
            desired = to / distance * traits.swim.speed * 1.6 * min(1, distance / 0.2)
        }
        // Don't bump into the diver (shy fish keep further away).
        let fromDiver = f.position - diver
        let d = simd_length(fromDiver)
        let personal = max(0.12, away * 0.85)
        if d < personal, d > 0.001 { desired += fromDiver / d * (personal - d) * 3 }

        f.velocity += (desired - f.velocity) * min(1, dt * 2)
        f.position += f.velocity * dt
        let flat = SIMD2<Float>(f.velocity.x, f.velocity.z)
        if simd_length(flat) > 0.01 {
            let wanted = atan2(-f.velocity.z, f.velocity.x)
            var diff = (wanted - f.yaw).truncatingRemainder(dividingBy: 2 * .pi)
            if diff > .pi { diff -= 2 * .pi } else if diff < -.pi { diff += 2 * .pi }
            f.yaw += diff * min(1, dt * 3)
        }
        let s = Float(clock - f.spinStart)
        let spin: Float = s < 1 ? (1 - pow(1 - s, 3)) * 2 * .pi : 0
        f.root.position = f.position + SIMD3(0, s < 1 ? sin(s * .pi) * 0.05 : 0, 0)
        f.root.orientation = simd_quatf(angle: f.yaw + spin, axis: [0, 1, 0])
    }
}

// MARK: - Mask, bubbles, joystick

/// The edge of the diving mask: dark round corners and a little shine.
private struct DiveMask: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 120, style: .continuous)
                    .strokeBorder(Color(hex: 0x0B2233), lineWidth: 44)
                RoundedRectangle(cornerRadius: 100, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 6)
                    .padding(44)
                Capsule()
                    .fill(Color(hex: 0x0B2233))
                    .frame(width: 70, height: geo.size.height * 0.16)
                    .position(x: geo.size.width / 2, y: geo.size.height - geo.size.height * 0.06)
            }
        }
    }
}

private struct DiveBubbles: View {
    let bubbles: [TapBubble]
    let now: Date

    var body: some View {
        Canvas { context, _ in
            for b in bubbles {
                let age = now.timeIntervalSince(b.born)
                guard age >= 0, age < b.life else { continue }
                let p = age / b.life
                let r = b.radius * (0.6 + 0.6 * p)
                let c = CGPoint(x: b.origin.x + b.drift * sin(p * .pi * 3), y: b.origin.y - b.rise * p)
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.9 * (1 - p))), lineWidth: 2)
            }
        }
    }
}

/// A thumb joystick: drag the knob; it springs back when you let go.
private struct Joystick: View {
    @Binding var value: CGVector
    /// Resets by itself when the finger lifts (or the touch is cancelled).
    @GestureState private var knob: CGSize = .zero
    private let radius: CGFloat = 70

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(0.25)).overlay(Circle().strokeBorder(.white, lineWidth: 3))
            Circle()
                .fill(Theme.sunshine)
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: 64, height: 64)
                .offset(knob)
        }
        .frame(width: radius * 2, height: radius * 2)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($knob) { g, state, _ in
                    var v = g.translation
                    let len = hypot(v.width, v.height)
                    if len > radius { v = CGSize(width: v.width / len * radius, height: v.height / len * radius) }
                    state = v
                }
        )
        .onChange(of: knob) { _, v in
            value = CGVector(dx: v.width / radius, dy: v.height / radius)
        }
        .animation(.spring(duration: 0.25), value: knob)
        .accessibilityLabel("Swim joystick")
    }
}

/// A button that works while held (swim up / down).
private struct HoldButton: View {
    let systemImage: String
    let label: String
    var onChange: (Bool) -> Void
    @GestureState private var pressed = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 28, weight: .bold))
            .foregroundStyle(Theme.ink)
            .frame(width: 76, height: 76)
            .background(Circle().fill(pressed ? Theme.sunshine : Theme.cream))
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($pressed) { _, state, _ in state = true }
            )
            .onChange(of: pressed) { _, isPressed in onChange(isPressed) }
            .accessibilityLabel(label)
    }
}


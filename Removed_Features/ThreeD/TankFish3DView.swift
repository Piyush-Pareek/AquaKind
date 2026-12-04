import Combine
import RealityKit
import SwiftUI

// One 3D tank for every fish the child has made. Each fish lives its own
// little life: it explores the whole tank (left, right, deep at the back,
// right up to the glass), visits the plants, naps somewhere cosy, chats with
// the others, rushes to food (bossy fish first, like real fish), does tricks
// it has learned, and gets grumpy if it's poked too much.

// MARK: - Talking to Home

/// What the tank tells Home every frame: where each fish is on screen, what
/// it's saying, and hearts to float up. Home reads it while it redraws.
final class TankTracker {
    struct Line {
        let text: String
        let until: Date
    }

    struct Heart {
        let point: CGPoint
        let born: Date
    }

    /// Each fish's body centre, in screen points (the tank view's space).
    var positions: [Fish.ID: CGPoint] = [:]
    /// About how big each fish looks (screen points), for finding the fish you tapped.
    var radius: [Fish.ID: CGFloat] = [:]
    var facingLeft: [Fish.ID: Bool] = [:]
    /// How much smaller it looks because it's further back (1 = at the glass).
    var depthScale: [Fish.ID: CGFloat] = [:]
    var viewSize = CGSize.zero
    /// What each fish is saying right now.
    var speech: [Fish.ID: Line] = [:]
    var hearts: [Heart] = []
    /// Food falling through the water right now (screen points), so the
    /// fish the child drew (who swim in 2D on top) can chase it too.
    var food: [UUID: CGPoint] = [:]
    /// Food a drawn fish has eaten: the tank takes it away next frame.
    var eatenFood: Set<UUID> = []
    /// The last tap on the glass (screen points), so drawn fish react to it.
    var lastTap: (point: CGPoint, at: Date)?
    /// Tricks for fish the child drew (they're 2D, drawn by DrawnFishLayer).
    var drawnTricks: [Fish.ID: (trick: Trick, skill: Int, at: Date)] = [:]
    /// A drawn fish was called by name: swim here (0…1 of the tank).
    var drawnCalls: [Fish.ID: (point: CGPoint, at: Date)] = [:]
    /// A drawn fish out of the water until `until`, then back in at `land` (0…1 of the tank).
    var drawnLeaps: [Fish.ID: (until: Date, land: CGPoint)] = [:]

    /// A fish's body centre in the prototype's 1194 × 834 space.
    func designPoint(of id: Fish.ID?) -> CGPoint? {
        guard let id, let p = positions[id], viewSize.width > 0, viewSize.height > 0 else { return nil }
        return CGPoint(x: p.x / viewSize.width * Theme.designSize.width,
                       y: p.y / viewSize.height * Theme.designSize.height)
    }

    /// The fish under a finger (screen points), if any.
    func fish(at point: CGPoint) -> Fish.ID? {
        var best: (Fish.ID, CGFloat)?
        for (id, p) in positions {
            let d = hypot(p.x - point.x, p.y - point.y)
            let r = (radius[id] ?? 50) * 1.25 + 12
            if d < r, d < (best?.1 ?? .infinity) { best = (id, d) }
        }
        return best?.0
    }

    /// When a fish last chatted by itself (so they don't talk too much).
    private var lastChatter = Date.distantPast

    /// A fish says something. Only one speech bubble shows at a time.
    /// Chatter on its own (`interrupt: false`) is rare: never over another
    /// bubble, and at most one line every 15 seconds. Replies to the child
    /// (`interrupt: true`) always show, replacing any other bubble.
    func say(_ id: Fish.ID, _ text: String, seconds: Double = 2.6, interrupt: Bool = false) {
        let now = Date.now
        if !interrupt {
            if speech.values.contains(where: { $0.until > now }) { return }
            if now.timeIntervalSince(lastChatter) < 15 { return }
            lastChatter = now
        }
        speech = [id: Line(text: text, until: now.addingTimeInterval(seconds))]
    }

    func addHeart(at point: CGPoint) {
        hearts.removeAll { Date.now.timeIntervalSince($0.born) > 2 }
        hearts.append(Heart(point: point, born: .now))
    }
}

/// "Come here!": a fish swims to a spot by the glass, stays a moment facing
/// you, then goes back to exploring.
struct FishCall: Equatable {
    /// Which fish (nil = Bubbles).
    var fishID: Fish.ID? = nil
    /// Where the centre of its drawing box goes, in the 1194 × 834 space.
    var point: CGPoint
    var facingLeft = false
    var start = Date.now
    var duration = 1.0
    /// A happy spin (with a hop) when it gets there.
    var spin = false
    /// Every fish comes to look (something new!), not just the curious ones.
    var everyone = false
}

/// A plant or decoration fish can visit (in the 1194 × 834 space).
struct TankPlace: Equatable {
    /// Where it stands on the sand.
    var base: CGPoint
    /// How tall it is.
    var height: CGFloat
    /// Somewhere cosy to nap or hide.
    var cosy: Bool
    var isCastle = false
    /// A bed: everyone sleeps here at night.
    var isBed = false
}

/// Something that happens in the tank.
struct TankEvent: Equatable, Identifiable {
    enum Kind: Equatable {
        /// Food from the jar at this x (1194 × 834 space). Leftover food
        /// nobody wants sinks to the sand.
        case food(designX: CGFloat, flakes: Int, leftover: Bool)
        /// A treat for one fish after a trick.
        case treat(Fish.ID)
        case trick(Fish.ID, Trick, skill: Int)
        /// A tap on a fish.
        case poke(Fish.ID)
        /// Loud knocking at a point, or the whole tank shook (nil).
        case startle(CGPoint?)
        /// The child is blowing bubbles here: playful fish come to play.
        case bubbles(CGPoint)
        /// Everyone comes to the glass to say hello.
        case greet
        /// A fish nuzzles the child's fingertip (a happy wiggle, no grumpiness).
        case nuzzle(Fish.ID)
        /// A fish leaps right out of the aquarium (Home draws the leap; the
        /// 3D fish hides meanwhile).
        case leap(Fish.ID, landing: CGPoint)
        /// The child said something to everyone: the fish gather and talk
        /// about it in turn, and the others look at whoever is speaking.
    }

    let id = UUID()
    let kind: Kind
    /// When it happened. A tank that's just been (re)built ignores old
    /// events, so coming back from another screen doesn't replay the meal.
    var at = Date.now
}

// MARK: - SwiftUI view

struct TankFish3DView: UIViewRepresentable, Equatable {
    var fishes: [Fish]
    var sad: Bool
    var call: FishCall?
    var events: [TankEvent] = []
    var places: [TankPlace] = []
    /// Leftover food lying on the sand.
    var leftovers = 0
    /// After bedtime: everyone sleeps.
    var night = false
    /// The fish are hungry: they nibble at the surface.
    var hungry = false
    var tracker: TankTracker

    /// Only update when something real changes, not on every animation frame.
    static func == (a: TankFish3DView, b: TankFish3DView) -> Bool {
        a.fishes == b.fishes && a.sad == b.sad && a.call == b.call && a.events == b.events
            && a.places == b.places && a.leftovers == b.leftovers && a.night == b.night && a.hungry == b.hungry
    }

    func makeCoordinator() -> TankStage { TankStage(tracker: tracker) }

    func makeUIView(context: Context) -> ARView {
        let view = Fish3DStage.makeARView()
        context.coordinator.install(in: view)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        let stage = context.coordinator
        stage.sync(fishes: fishes, sad: sad)
        stage.setScene(places: places, leftovers: leftovers, night: night, hungry: hungry)
        if let call { stage.answer(call) }
        stage.handle(events)
    }
}

// MARK: - One fish in the tank

/// A trip a fish was called on.
struct Trip {
    var from: SIMD3<Float>? = nil
    let to: SIMD3<Float>
    let start: Double
    let duration: Double
    /// Which way to face once there (0 = right, π = left).
    let facing: Float
    /// Seconds to stay there before exploring again.
    let stay: Double
}

/// A trick in progress.
struct TrickRun {
    let trick: Trick
    let start: Double
    let duration: Double
    let skill: Int
}

final class FishActor {
    var fish: Fish
    /// Where the fish is and which way it faces.
    let root = Entity()
    /// Stretches the model into the shape the child picked (and puffs up).
    let shaper = Entity()
    let model: Entity
    var playback: AnimationPlaybackController?

    var position: SIMD3<Float> = .zero
    var velocity: SIMD3<Float> = .zero
    var yaw: Float = 0
    var pitch: Float = 0
    var roll: Float = 0
    /// Face this way instead of the way it's swimming.
    var wantedYaw: Float?

    var target: SIMD3<Float> = .zero
    var nextTarget: Double = 0
    var restSpot = false
    /// Hovering at a plant or decoration, nibbling.
    var nibbleUntil: Double = 0
    var trip: Trip?
    var spinStart: Double?
    var trick: TrickRun?

    /// Food: when it notices, and the flake it's after.
    var noticeFoodAt: Double = .infinity
    /// Recent taps, to know when it's had enough.
    var pokes: [Double] = []
    var puffUntil: Double = 0
    var grumpyUntil: Double = 0
    var chompStart: Double = -10
    var wiggleStart: Double = -10
    /// Out of the water, leaping (drawn by Home) until then.
    var hiddenUntil: Double = -10
    var lookUntil: Double = 0
    var startleUntil: Double = 0
    /// Chatting (holding still, facing a friend) until then.
    var chatUntil: Double = 0
    weak var chatPartner: FishActor?
    var nextChat: Double = 10
    /// Racing after a friend until then.
    weak var chasing: FishActor?
    /// In a group chat: the friend it's looking at (whoever is talking).
    weak var listeningTo: FishActor?
    /// Talking in a group chat (faces the child) until then.
    var speakingUntil: Double = 0
    var chaseUntil: Double = 0

    let phase = Float.random(in: 0...(2 * .pi))
    var skinKey: Int?

    init(fish: Fish, model: Entity) {
        self.fish = fish
        self.model = model
        root.addChild(shaper)
        shaper.addChild(model)
    }

    var isBusy: Bool { trip != nil || trick != nil || chatPartner != nil || chasing != nil }
}

/// A bit of food in the water.
final class Flake {
    let id = UUID()
    let entity: ModelEntity
    var position: SIMD3<Float>
    let leftover: Bool
    /// A treat meant for one fish.
    let forFish: FishActor?
    var landedAt: Double?

    init(entity: ModelEntity, position: SIMD3<Float>, leftover: Bool, forFish: FishActor?) {
        self.entity = entity
        self.position = position
        self.leftover = leftover
        self.forFish = forFish
    }
}

// MARK: - The tank

final class TankStage {
    /// The camera sees exactly this much height (metres) at the glass, so
    /// 1 prototype unit = 1 mm there.
    static let visibleHeight: Float = 0.834
    static let cameraDistance: Float = visibleHeight / 2 / tan(Float.pi / 12)
    /// The far back of the tank, and how close fish come to the glass.
    static let back: Float = -1.7
    static let front: Float = 0.22
    /// Fish are this much smaller than the painting's design size.
    static let fishScale: Float = 0.6

    private let tracker: TankTracker
    private let anchor = AnchorEntity(world: .zero)
    private weak var view: ARView?
    private var actors: [Fish.ID: FishActor] = [:]
    private var loading: Set<Fish.ID> = []
    private var bubblesID: Fish.ID?
    private var lastFishes: [Fish] = []
    private var updates: Cancellable?
    private var viewSize = CGSize(width: 1194, height: 834)
    private var sad = false
    private var clock: Double = 0
    private var lastCall: FishCall?
    private var pendingCall: FishCall?
    private var handled: Set<UUID> = []
    private var pendingEvents: [TankEvent] = []

    private var places: [TankPlace] = []
    private var night = false
    private var hungry = false
    private var flakes: [Flake] = []
    private var sandFlakes: [ModelEntity] = []
    private var nextHungryLine: Double = 20
    private var nextChatCheck: Double = 8
    private var nextSnore: Double = 3
    private var chatLines: [(speaker: FishActor, text: String, at: Double)] = []
    /// A group chat the child started.
    private var talkLines: [(speaker: FishActor, text: String, at: Double)] = []
    private var talkEnds: Double = 0

    init(tracker: TankTracker) {
        self.tracker = tracker
    }

    func install(in view: ARView) {
        self.view = view
        view.scene.addAnchor(anchor)

        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 30
        camera.position = [0, 0, Self.cameraDistance]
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

        // Move every fish a little, every frame.
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.step(dt: Float(min(event.deltaTime, 1.0 / 20)))
        }
    }

    // MARK: Updates from SwiftUI

    /// Adds new fish, removes ones that are gone, and re-skins / re-shapes
    /// any that changed.
    func sync(fishes: [Fish], sad: Bool) {
        guard fishes != lastFishes || sad != self.sad else { return }
        lastFishes = fishes
        self.sad = sad
        bubblesID = (fishes.first { $0.kind == .bubbles } ?? fishes.first)?.id

        let ids = Set(fishes.map(\.id))
        for (id, actor) in actors where !ids.contains(id) {
            actor.root.removeFromParent()
            actors[id] = nil
            tracker.positions[id] = nil
            tracker.radius[id] = nil
        }
        for fish in fishes {
            if let actor = actors[fish.id] {
                actor.fish = fish
                actor.applyShape()
                updateSkin(actor)
            } else if !loading.contains(fish.id) {
                loading.insert(fish.id)
                Task { await addActor(for: fish) }
            }
        }
    }

    func setScene(places: [TankPlace], leftovers: Int, night: Bool, hungry: Bool) {
        self.places = places
        self.hungry = hungry
        if night != self.night {
            self.night = night
            for actor in actors.values { actor.nextTarget = 0 }
        }
        syncSandFlakes(leftovers)
    }

    /// Home called a fish. It starts once every fish has loaded.
    func answer(_ call: FishCall) {
        guard call != lastCall else { return }
        lastCall = call
        // Too old to matter (the tank was rebuilt long after).
        guard call.start.addingTimeInterval(call.duration + 1).timeIntervalSinceNow > 0 else { return }
        pendingCall = call
    }

    func handle(_ events: [TankEvent]) {
        for event in events where !handled.contains(event.id) {
            handled.insert(event.id)
            guard Date.now.timeIntervalSince(event.at) < 3 else { continue }
            pendingEvents.append(event)
        }
        if handled.count > 400 { handled = Set(events.map(\.id)) }
    }

    // MARK: Adding fish

    private func addActor(for fish: Fish) async {
        defer { loading.remove(fish.id) }
        guard let model = await Fish3DLibrary.shared.makeFish(),
              let latest = lastFishes.first(where: { $0.id == fish.id }) else { return }
        let actor = FishActor(fish: latest, model: model)

        if latest.kind == .bubbles {
            // Bubbles starts near the middle, to say hello.
            actor.position = SIMD3(0.03, 0, -0.15)
            actor.nextTarget = clock + 2
        } else {
            actor.position = randomSpot(for: latest.traits)
        }
        actor.target = actor.position
        actor.yaw = Bool.random() ? 0 : .pi
        actor.nextChat = clock + Double.random(in: 8...20)
        actor.applyShape()
        anchor.addChild(actor.root)
        actors[fish.id] = actor

        if let animated = Fish3DStage.firstAnimated(in: model), let swim = animated.availableAnimations.first {
            actor.playback = animated.playAnimation(swim.repeat(), transitionDuration: 0.2)
            actor.playback?.speed = latest.traits.animationSpeed
        }
        updateSkin(actor)
    }

    // MARK: Skins

    private func updateSkin(_ actor: FishActor) {
        // Only Bubbles shows hunger for now.
        let sadSkin = sad && actor.fish.id == bubblesID
        let key = FishSkin.key(for: actor.fish, sad: sadSkin, scale: 3)
        guard key != actor.skinKey else { return }
        actor.skinKey = key
        guard let image = FishSkin.image(for: actor.fish, sad: sadSkin, scale: 3) else { return }

        Task {
            guard let texture = try? await TextureResource(image: image, options: .init(semantic: .color)),
                  actor.skinKey == key else { return }
            var skin = PhysicallyBasedMaterial()
            skin.baseColor = .init(texture: .init(texture))
            skin.roughness = .init(floatLiteral: 0.55)
            skin.metallic = .init(floatLiteral: 0)
            Fish3DStage.visit(actor.model) { entity in
                guard var model = entity.components[ModelComponent.self] else { return }
                let slots = Fish3DStage.skinSlots(in: model.mesh)
                guard !slots.isEmpty else { return }
                for slot in slots where slot < model.materials.count {
                    model.materials[slot] = skin
                }
                entity.components.set(model)
            }
        }
    }

    // MARK: Calls ("come here!")

    private func start(_ call: FishCall) {
        guard let id = call.fishID ?? bubblesID, let main = actors[id] else { return }
        let begins = clock + call.start.timeIntervalSinceNow
        let side: Float = call.facingLeft ? -1 : 1
        // Home gives the centre of the drawing box; the 3D body centre is a
        // little towards the head from there.
        let to = clampedToTank(world(design: call.point) + SIMD3(0.030 * Self.fishScale * side, -0.003, 0))
        endChat(main)
        main.trip = Trip(to: to, start: begins, duration: call.duration,
                         facing: call.facingLeft ? .pi : 0, stay: 3.5)
        main.spinStart = call.spin ? begins + call.duration : nil

        // Friends come to look too, a little behind and to each side.
        var n = 0
        for actor in actors.values where actor !== main {
            guard call.everyone || actor.fish.traits.comesToLook else { continue }
            n += 1
            endChat(actor)
            let right: Float = n.isMultiple(of: 2) ? 1 : -1
            let ring = Float((n + 1) / 2)
            let spot = clampedToTank(to + SIMD3(right * (0.14 + 0.05 * ring),
                                                n.isMultiple(of: 2) ? 0.05 : -0.04,
                                                -0.12 - 0.1 * ring))
            actor.trip = Trip(to: spot, start: begins + Double.random(in: 0...0.3),
                              duration: call.duration * 1.5, facing: right > 0 ? .pi : 0, stay: 3)
        }
    }

    // MARK: Events

    private func run(_ event: TankEvent) {
        switch event.kind {
        case .food(let x, let count, let leftover):
            dropFood(designX: x, count: count, leftover: leftover)
        case .treat(let id):
            guard let actor = actors[id] else { return }
            let front = SIMD3<Float>(cos(actor.yaw) * 0.06, 0.14, -sin(actor.yaw) * 0.06)
            addFlake(at: clampedToTank(actor.position + front), leftover: false, forFish: actor)
            actor.noticeFoodAt = clock + 0.2
        case .trick(let id, let trick, let skill):
            guard let actor = actors[id] else { return }
            endChat(actor)
            actor.trip = nil
            actor.chasing = nil
            let duration = 0.9 + Double(100 - skill) / 100 * 0.9
            actor.trick = TrickRun(trick: trick, start: clock, duration: duration, skill: skill)
            SoundPlayer.shared.play(.whoosh, volume: 0.5)
        case .poke(let id):
            guard let actor = actors[id] else { return }
            poke(actor)
        case .startle(let point):
            startle(at: point)
        case .bubbles(let point):
            for actor in actors.values where !actor.isBusy && !night && actor.fish.traits.comesToLook {
                let z = Float.random(in: -0.4...0)
                actor.target = clampedToTank(unproject(design: point, z: z))
                actor.restSpot = false
                actor.nextTarget = clock + 4
            }
        case .leap(let id, let landing):
            guard let actor = actors[id] else { return }
            actor.trick = nil
            actor.hiddenUntil = clock + HomeLeap.duration
            // It comes back where it splashed in (no jumping back to where it was).
            let spot = clampedToTank(unproject(design: landing, z: 0))
            actor.position = spot
            actor.target = spot
            actor.velocity = .zero
        case .nuzzle(let id):
            guard let actor = actors[id] else { return }
            actor.wiggleStart = clock
            actor.lookUntil = clock + 0.8
            if let p = tracker.positions[id] { tracker.addHeart(at: CGPoint(x: p.x, y: p.y - 20)) }
        case .greet:
            guard !night else { return }
            start(FishCall(point: SwimPath.home, start: .now, duration: 1.4, everyone: true))
            if let id = bubblesID {
                tracker.say(id, "Good to see you!", seconds: 3)
            }
        }
    }

    private func poke(_ actor: FishActor) {
        let id = actor.fish.id
        if night {
            tracker.say(id, FishTalk.night.randomElement()!)
            return
        }
        actor.pokes.append(clock)
        actor.pokes.removeAll { clock - $0 > 6 }
        let traits = actor.fish.traits
        if clock < actor.grumpyUntil || (traits.patience.map { actor.pokes.count > $0 } ?? false) {
            // Too much! Puff up, blow a raspberry, and swim off somewhere cosy.
            if clock >= actor.grumpyUntil {
                actor.puffUntil = clock + 1.6
                SoundPlayer.shared.play(.grumpy, volume: 0.6)
            }
            actor.grumpyUntil = clock + 8
            tracker.say(id, FishTalk.grumpy(traits), interrupt: true)
            endChat(actor)
            actor.trip = nil
            actor.target = cosySpot(for: actor) ?? randomSpot(for: traits)
            actor.restSpot = traits == .sleepy
            actor.nextTarget = clock + 12
            actor.pokes = []
        } else {
            actor.wiggleStart = clock
            actor.lookUntil = clock + 1.4
            if let p = tracker.positions[id] { tracker.addHeart(at: CGPoint(x: p.x, y: p.y - 30)) }
            tracker.say(id, FishTalk.petted(traits))
        }
    }

    private func startle(at point: CGPoint?) {
        for actor in actors.values {
            actor.trip = nil
            endChat(actor)
            var away: SIMD3<Float>
            if let point {
                away = actor.position - world(design: point)
                away.z = 0
            } else {
                away = SIMD3(Float.random(in: -1...1), Float.random(in: -0.5...0.5), Float.random(in: -1...0.3))
            }
            let len = max(0.001, simd_length(away))
            actor.velocity = away / len * 0.55
            actor.startleUntil = clock + 1.1
            actor.nextTarget = clock + 1.2
        }
        let talker = actors.values.first { $0.fish.traits == .shy } ?? actors.values.randomElement()
        if let talker {
            tracker.say(talker.fish.id, (point == nil ? FishTalk.earthquake : FishTalk.tooLoud).randomElement()!,
                        interrupt: true)
        }
    }

    // MARK: Food

    private func dropFood(designX: CGFloat, count: Int, leftover: Bool) {
        let top = limits(at: 0).yMax + 0.02
        let x = world(design: CGPoint(x: designX, y: 0)).x
        for i in 0..<count {
            let p = SIMD3<Float>(x + Float.random(in: -0.04...0.04), top + Float(i) * 0.015,
                                 Float.random(in: -0.25...0.05))
            addFlake(at: p, leftover: leftover, forFish: nil)
        }
        guard !leftover else {
            // Everyone is full: they don't come.
            if let actor = actors.values.randomElement() {
                tracker.say(actor.fish.id, FishTalk.full.randomElement()!)
            }
            return
        }
        for actor in actors.values where actor.noticeFoodAt == .infinity {
            actor.noticeFoodAt = clock + actor.fish.traits.foodDelay + Double.random(in: 0...0.2)
        }
    }

    private func addFlake(at p: SIMD3<Float>, leftover: Bool, forFish: FishActor?) {
        let entity = ModelEntity(mesh: .generateSphere(radius: 0.007),
                                 materials: [SimpleMaterial(color: UIColor(red: 0.95, green: 0.55, blue: 0.25, alpha: 1),
                                                            isMetallic: false)])
        entity.position = p
        anchor.addChild(entity)
        flakes.append(Flake(entity: entity, position: p, leftover: leftover, forFish: forFish))
    }

    private func updateFlakes(dt: Float) {
        // Gobbled by a drawn fish.
        if !tracker.eatenFood.isEmpty {
            flakes.removeAll { flake in
                guard tracker.eatenFood.contains(flake.id) else { return false }
                flake.entity.removeFromParent()
                return true
            }
            tracker.eatenFood.removeAll()
        }
        defer {
            var food: [UUID: CGPoint] = [:]
            for flake in flakes where !flake.leftover && flake.landedAt == nil && flake.forFish == nil {
                food[flake.id] = screen(flake.position)
            }
            tracker.food = food
        }
        for flake in flakes {
            let sand = limits(at: flake.position.z).yMin - 0.02
            if flake.position.y > sand {
                flake.position.y -= 0.045 * dt
                flake.position.x += sin(Float(clock) * 2 + flake.position.z * 40) * 0.01 * dt
            } else if flake.landedAt == nil {
                flake.landedAt = clock
            }
            flake.entity.position = flake.position
        }
        // Food that reaches the sand stays right where it landed (leftovers
        // until they're netted out in Aqua Care). Only uneaten food from a
        // normal meal fades after a good while.
        flakes.removeAll { flake in
            guard let landed = flake.landedAt, !flake.leftover, clock - landed > 40 else { return false }
            flake.entity.removeFromParent()
            return true
        }
    }

    private func syncSandFlakes(_ count: Int) {
        // Leftover flakes already lying where they fell count first, so
        // there's no extra pile; netting them out removes them from the sand.
        var landed = flakes.filter { $0.leftover && $0.landedAt != nil }
        while landed.count > count, let last = landed.popLast() {
            last.entity.removeFromParent()
            flakes.removeAll { $0 === last }
        }
        let pile = max(0, count - landed.count)
        while sandFlakes.count > pile {
            sandFlakes.removeLast().removeFromParent()
        }
        while sandFlakes.count < min(pile, 12) {
            let i = sandFlakes.count
            let entity = ModelEntity(mesh: .generateSphere(radius: 0.008),
                                     materials: [SimpleMaterial(color: UIColor(red: 0.55, green: 0.35, blue: 0.2, alpha: 1),
                                                                isMetallic: false)])
            let z = -0.1 - Float(i % 3) * 0.12
            let l = limits(at: z)
            entity.position = SIMD3(Float(i % 5 - 2) * 0.12 + Float(i) * 0.013, l.yMin - 0.01, z)
            anchor.addChild(entity)
            sandFlakes.append(entity)
        }
    }

    /// Rushing to the nearest flake and gulping it. Returns false if there's
    /// nothing to eat (or it hasn't noticed yet).
    private func chaseFood(_ actor: FishActor, dt: Float) -> Bool {
        guard clock >= actor.noticeFoodAt else { return false }
        let mine = flakes.filter { !$0.leftover && $0.landedAt == nil && ($0.forFish == nil || $0.forFish === actor) }
        guard let flake = mine.min(by: { simd_distance($0.position, actor.position) < simd_distance($1.position, actor.position) })
        else {
            actor.noticeFoodAt = .infinity
            return false
        }
        let toFlake = flake.position - actor.position
        let distance = simd_length(toFlake)
        if distance < 0.04 {
            flake.entity.removeFromParent()
            flakes.removeAll { $0 === flake }
            actor.chompStart = clock
            SoundPlayer.shared.play(.chomp, volume: 0.5)
            if Int.random(in: 0..<3) == 0 { tracker.say(actor.fish.id, FishTalk.yum.randomElement()!, seconds: 1.6) }
            return true
        }
        let swim = actor.fish.traits.swim
        let desired = toFlake / max(distance, 0.001) * swim.speed * actor.fish.traits.foodRush
        actor.velocity += (desired - actor.velocity) * min(1, dt * 4)
        actor.position = clampedToTank(actor.position + actor.velocity * dt)
        return true
    }

    // MARK: Every frame

    private func step(dt: Float) {
        guard dt > 0 else { return }
        clock += Double(dt)
        if let size = view?.bounds.size, size.width > 0, size.height > 0 { viewSize = size }
        tracker.viewSize = viewSize

        if loading.isEmpty, !actors.isEmpty {
            if let call = pendingCall {
                pendingCall = nil
                start(call)
            }
            let events = pendingEvents
            pendingEvents = []
            events.forEach(run)
        }

        updateFlakes(dt: dt)
        updateChats()

        let all = Array(actors.values)
        for actor in all {
            if actor.trick != nil {
                holdStill(actor, dt: dt)
            } else if clock < actor.startleUntil {
                actor.velocity *= max(0, 1 - dt * 1.5)
                actor.position = clampedToTank(actor.position + actor.velocity * dt)
            } else if followTrip(actor, dt: dt) {
                // called over
            } else if chaseFood(actor, dt: dt) {
                // eating
            } else if clock < actor.chatUntil {
                holdStill(actor, dt: dt)
                if let partner = actor.chatPartner {
                    let d = partner.position - actor.position
                    actor.wantedYaw = atan2(-d.z, d.x)
                }
            } else if let leader = actor.chasing, clock < actor.chaseUntil {
                chase(actor, leader, dt: dt)
            } else {
                actor.chasing = nil
                swimFreely(actor, among: all, dt: dt)
            }
            place(actor, dt: dt)
        }
        maybeStartChat(all)
        maybeSayHungry(all)
        if night, clock > nextSnore, let sleeper = all.randomElement() {
            nextSnore = clock + Double.random(in: 5...9)
            tracker.say(sleeper.fish.id, ["Zzz…", "Zzz… zzz…", "Mmm… flakes…"].randomElement()!, seconds: 2.2)
        }
    }

    private func holdStill(_ actor: FishActor, dt: Float) {
        actor.velocity *= max(0, 1 - dt * 4)
        actor.position = clampedToTank(actor.position + actor.velocity * dt
                                       + SIMD3(0, sin(Float(clock) * 2 + actor.phase) * 0.004 * dt, 0))
    }

    /// Swimming to where it was called, then staying a moment. Returns false
    /// when it isn't on a trip (so it does something else).
    private func followTrip(_ actor: FishActor, dt: Float) -> Bool {
        guard var trip = actor.trip, clock >= trip.start else { return false }
        let from = trip.from ?? actor.position
        if trip.from == nil {
            trip.from = from
            actor.trip = trip
        }
        let p = Float((clock - trip.start) / trip.duration)
        if p < 1 {
            let q = 2 - 2 * p
            let eased = p < 0.5 ? 2 * p * p : 1 - q * q / 2
            let next = from + (trip.to - from) * eased
            actor.velocity = (next - actor.position) / dt
            actor.position = next
            // Face where it's going, then turn to face you at the end
            // (or whoever is talking, in a group chat).
            actor.wantedYaw = p > 0.8 ? groupYaw(actor) ?? trip.facing : nil
            return true
        }
        if clock < trip.start + trip.duration + trip.stay {
            actor.velocity = .zero
            actor.position = trip.to + SIMD3(0, sin(Float(clock) * 2 + actor.phase) * 0.004, 0)
            actor.wantedYaw = groupYaw(actor) ?? trip.facing
            return true
        }
        actor.trip = nil
        actor.nextTarget = 0 // somewhere new to explore
        return false
    }

    /// Exploring the whole tank, each fish in its own style: visiting plants,
    /// napping somewhere cosy, nibbling at the surface when hungry.
    private func swimFreely(_ actor: FishActor, among all: [FishActor], dt: Float) {
        let traits = actor.fish.traits
        let swim = traits.swim
        actor.wantedYaw = clock < actor.lookUntil ? lookYaw(actor) : nil

        // Somewhere new every few seconds (or once it gets there).
        let arrived = !actor.restSpot && simd_distance(actor.position, actor.target) < 0.06
        if arrived && actor.nibbleUntil == 0 && Float.random(in: 0...1) < 0.35 {
            actor.nibbleUntil = clock + Double.random(in: 1.5...3)
        }
        if clock > actor.nextTarget || (arrived && clock > actor.nibbleUntil) {
            pickTarget(for: actor)
        }

        let speedFactor: Float = night ? 0.4 : 1
        let toTarget = actor.target - actor.position
        let distance = simd_length(toTarget)
        var desired = SIMD3<Float>.zero
        if clock < actor.nibbleUntil {
            // Nibbling: little forward-and-back pecks.
            let peck = sin(Float(clock) * 9 + actor.phase) * 0.03
            desired = SIMD3(cos(actor.yaw) * peck, 0, -sin(actor.yaw) * peck)
        } else if distance > 0.001 {
            let direction = toTarget / distance
            let pace = swim.speed * speedFactor * min(1, distance / 0.25)
            desired = direction * pace
            let side = SIMD3<Float>(-direction.z, 0, direction.x)
            desired += side * sin(Float(clock) * 0.8 + actor.phase) * pace * 0.35
        }
        // Playful fish bob up and down.
        desired.y += sin(Float(clock) * 3 + actor.phase) * swim.zigzag * speedFactor

        // Keep a little space from the others.
        for other in all where other !== actor {
            let away = actor.position - other.position
            let d = simd_length(away)
            if d > 0.0001, d < 0.12 {
                desired += away / d * (0.12 - d) * 2.5
            }
        }

        actor.velocity += (desired - actor.velocity) * min(1, dt * 1.5)
        actor.position = clampedToTank(actor.position + actor.velocity * dt)
    }

    private func pickTarget(for actor: FishActor) {
        let traits = actor.fish.traits
        actor.restSpot = false
        actor.nibbleUntil = 0
        actor.nextTarget = clock + Double.random(in: 5...10)

        if night {
            // Bedtime: everyone goes to a bed if there is one, else somewhere
            // cosy, else the sand.
            actor.target = bedSpot(for: actor) ?? cosySpot(for: actor) ?? sandSpot(for: traits)
            actor.restSpot = true
            actor.nextTarget = clock + Double.random(in: 20...40)
            return
        }
        let roll = Float.random(in: 0...1)
        if traits.swim.restChance > 0, roll < traits.swim.restChance {
            // A nap: in the castle if there is one, else somewhere cosy, else the sand.
            actor.target = cosySpot(for: actor) ?? sandSpot(for: traits)
            actor.restSpot = true
            actor.nextTarget = clock + Double.random(in: 12...18)
        } else if hungry, roll < 0.4 {
            // Hungry fish nibble at the surface, looking for food.
            let z = Float.random(in: traits.swim.depth.clamped(to: -0.6...Self.front))
            var spot = randomSpot(for: traits)
            spot.z = z
            spot.y = limits(at: z).yMax
            actor.target = clampedToTank(spot)
        } else if !places.isEmpty, roll < 0.55 {
            // Visit a plant or decoration (shy fish pick hiding places).
            let choices = traits.likesCosySpots ? places.filter(\.cosy) : places
            let place = (choices.isEmpty ? places : choices).randomElement()!
            let z = Float.random(in: traits.swim.depth.clamped(to: -0.7...0))
            let point = CGPoint(x: place.base.x + CGFloat.random(in: -30...30),
                                y: place.base.y - place.height * CGFloat.random(in: 0.3...0.8))
            actor.target = clampedToTank(unproject(design: point, z: z))
        } else {
            actor.target = randomSpot(for: traits)
        }
    }

    private func cosySpot(for actor: FishActor) -> SIMD3<Float>? {
        guard actor.fish.traits.likesCosySpots else { return nil }
        let place = places.filter(\.isBed).randomElement() ?? places.first(where: \.isCastle) ?? places.filter(\.cosy).randomElement()
        guard let place else { return nil }
        let point = CGPoint(x: place.base.x, y: place.base.y - place.height * 0.25)
        return clampedToTank(unproject(design: point, z: -0.25))
    }

    /// A bed for the night: each fish has its favourite (spread over the beds).
    private func bedSpot(for actor: FishActor) -> SIMD3<Float>? {
        let beds = places.filter(\.isBed)
        guard !beds.isEmpty else { return nil }
        let index = Int(actor.fish.id.uuid.0) % beds.count
        let bed = beds[index]
        let point = CGPoint(x: bed.base.x + CGFloat.random(in: -14...14), y: bed.base.y - bed.height * 0.3)
        return clampedToTank(unproject(design: point, z: -0.2))
    }

    private func sandSpot(for traits: Personality) -> SIMD3<Float> {
        var spot = randomSpot(for: traits)
        spot.y = limits(at: spot.z).yMin
        return spot
    }

    private func lookYaw(_ actor: FishActor) -> Float {
        // Turn partly towards the child (the camera is at +z).
        cos(actor.yaw) >= 0 ? -.pi / 4 : -3 * .pi / 4
    }

    private func chase(_ actor: FishActor, _ leader: FishActor, dt: Float) {
        let behind = leader.position - SIMD3(cos(leader.yaw), 0, -sin(leader.yaw)) * 0.1
        let to = behind - actor.position
        let distance = max(0.001, simd_length(to))
        let desired = to / distance * actor.fish.traits.swim.speed * 1.8 * min(1, distance / 0.1)
        actor.velocity += (desired - actor.velocity) * min(1, dt * 3)
        actor.position = clampedToTank(actor.position + actor.velocity * dt)
    }

    // MARK: Chats between fish

    private func maybeStartChat(_ all: [FishActor]) {
        guard clock > nextChatCheck, !night, chatLines.isEmpty, talkLines.isEmpty, all.count > 1 else { return }
        nextChatCheck = clock + 3
        let free = all.filter { !$0.isBusy && clock > $0.nextChat && clock > $0.grumpyUntil && !$0.restSpot }
        for a in free {
            guard let b = free.first(where: { $0 !== a && simd_distance($0.position, a.position) < 0.4 }) else { continue }
            guard Bool.random() else { return }
            // Two lines at most: fish chats stay short.
            let lines = Array(FishTalk.chat((a.fish.name, a.fish.traits), (b.fish.name, b.fish.traits),
                                            plants: places.contains { !$0.isCastle }, castle: places.contains(where: \.isCastle)).prefix(2))
            let duration = Double(lines.count) * 2.2 + 0.5
            for (actor, partner) in [(a, b), (b, a)] {
                actor.chatPartner = partner
                actor.chatUntil = clock + duration
                actor.nextChat = clock + Double.random(in: 90...150)
            }
            chatLines = lines.enumerated().map { i, line in
                (speaker: line.speaker == 0 ? a : b, text: line.text, at: clock + Double(i) * 2.2)
            }
            // "Race!" or "Tag!" ends in a chase.
            if lines.contains(where: { $0.text.contains("race") || $0.text.contains("Tag") }) {
                b.chasing = nil
                a.chasing = b
                a.chaseUntil = clock + duration + 5
                b.target = randomSpot(for: b.fish.traits)
                b.nextTarget = clock + duration + 5
            }
            return
        }
    }

    /// In a group chat: the speaker turns to the child, everyone else turns
    /// to look at the speaker.
    private func groupYaw(_ actor: FishActor) -> Float? {
        if clock < actor.speakingUntil { return lookYaw(actor) }
        guard let speaker = actor.listeningTo else { return nil }
        let d = speaker.position - actor.position
        return atan2(-d.z, d.x)
    }

    private func updateChats() {
        // The group chat: one fish speaks, the rest look at it.
        while let first = talkLines.first, clock >= first.at {
            talkLines.removeFirst()
            let speaker = first.speaker
            tracker.say(speaker.fish.id, first.text, seconds: 2.7, interrupt: true)
            speaker.wiggleStart = clock
            speaker.speakingUntil = clock + 2.5
            speaker.listeningTo = nil
            for actor in actors.values where actor !== speaker && actor.trip != nil {
                actor.listeningTo = speaker
            }
        }
        if talkLines.isEmpty, clock > talkEnds {
            for actor in actors.values where actor.listeningTo != nil { actor.listeningTo = nil }
        }

        while let first = chatLines.first, clock >= first.at {
            chatLines.removeFirst()
            tracker.say(first.speaker.fish.id, first.text, seconds: 2.3, interrupt: true)
        }
        for actor in actors.values where actor.chatPartner != nil && clock >= actor.chatUntil {
            actor.chatPartner = nil
        }
    }

    private func endChat(_ actor: FishActor) {
        guard let partner = actor.chatPartner else { return }
        actor.chatPartner = nil
        actor.chatUntil = 0
        partner.chatPartner = nil
        partner.chatUntil = 0
        chatLines.removeAll()
    }

    private func maybeSayHungry(_ all: [FishActor]) {
        guard hungry, !night, clock > nextHungryLine, let actor = all.randomElement() else { return }
        nextHungryLine = clock + Double.random(in: 35...60)
        tracker.say(actor.fish.id, ["I'm hungry!", "Is it food time?", "My tummy is rumbling…"].randomElement()!)
    }

    // MARK: Putting each fish in place

    /// Puts the fish where it is, facing the way it swims (any direction:
    /// left, right, towards you, away), leaning into turns, doing tricks.
    private func place(_ actor: FishActor, dt: Float) {
        let flat = SIMD2<Float>(actor.velocity.x, actor.velocity.z)
        var yawTarget = actor.yaw
        if let wanted = actor.wantedYaw {
            yawTarget = wanted
        } else if simd_length(flat) > 0.01 {
            yawTarget = atan2(-actor.velocity.z, actor.velocity.x)
        }
        let turn = angleDiff(yawTarget, actor.yaw) * min(1, dt * 3)
        actor.yaw += turn

        // Lean into turns; nose up when climbing, down when diving.
        let lean = max(-0.35, min(0.35, -turn / dt * 0.12))
        actor.roll += (lean - actor.roll) * min(1, dt * 4)
        let speed = simd_length(actor.velocity)
        let climb: Float = speed > 0.01 ? max(-0.6, min(0.6, atan2(actor.velocity.y, simd_length(flat)))) : 0
        actor.pitch += (climb * 0.7 - actor.pitch) * min(1, dt * 3)

        var extraYaw: Float = 0
        var extraPitch: Float = 0
        var extraRoll: Float = 0
        var hop: Float = 0

        // Staying still facing you: a gentle sway shows it's round.
        if actor.trip != nil, actor.wantedYaw != nil {
            extraYaw = sin(Float(clock) * 2 * .pi / 4.4 + actor.phase) * 0.35
        }
        // A happy spin with a hop.
        if let spinStart = actor.spinStart {
            let p = Float((clock - spinStart) / 1.1)
            if p >= 1 {
                actor.spinStart = nil
            } else if p >= 0 {
                extraYaw += (1 - pow(1 - p, 3)) * 2 * .pi
                hop = sin(p * .pi) * 0.05
            }
        }
        // A happy wiggle after a gentle tap.
        let w = Float(clock - actor.wiggleStart)
        if w < 0.7 {
            extraYaw += sin(w * 28) * 0.25 * (1 - w / 0.7)
        }
        // Tricks: wobbly while learning, crisp once trained.
        if let trick = actor.trick {
            let p = Float((clock - trick.start) / trick.duration)
            if p >= 1 {
                actor.trick = nil
                tracker.say(actor.fish.id, FishTalk.trickDone(trick.trick, skill: trick.skill), seconds: 2.4, interrupt: true)
                if trick.skill >= 60, let pos = tracker.positions[actor.fish.id] {
                    tracker.addHeart(at: CGPoint(x: pos.x, y: pos.y - 30))
                }
            } else {
                let skill = Float(trick.skill) / 100
                let eased = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
                // Below 35% it only manages half and tumbles back.
                let angle = trick.skill >= 35 ? eased * 2 * .pi : sin(p * .pi) * .pi
                let wobble = (1 - skill) * 0.3 * sin(p * 26)
                switch trick.trick {
                case .roll:
                    extraRoll += angle + wobble
                case .spin:
                    extraYaw += angle + wobble
                case .jump:
                    hop = sin(p * .pi) * (0.06 + 0.08 * skill)
                    extraPitch += sin(p * 2 * .pi) * 0.5 + wobble
                case .flip:
                    extraPitch += angle + wobble
                    hop = sin(p * .pi) * 0.06
                case .dance:
                    extraYaw += sin(p * 8 * .pi) * (0.3 + 0.3 * skill)
                    extraRoll += sin(p * 4 * .pi) * 0.3 + wobble
                    hop = abs(sin(p * 4 * .pi)) * 0.02
                }
            }
        }

        actor.root.position = actor.position + SIMD3<Float>(0, hop, 0)
        actor.root.isEnabled = clock >= actor.hiddenUntil
        actor.root.orientation = simd_quatf(angle: actor.yaw + extraYaw, axis: [0, 1, 0])
            * simd_quatf(angle: actor.pitch + extraPitch, axis: [0, 0, 1])
            * simd_quatf(angle: actor.roll + extraRoll, axis: [1, 0, 0])

        // Puffed up when grumpy; a little gulp when eating.
        var puff: Float = 1
        if clock < actor.puffUntil {
            let p = Float(1 - (actor.puffUntil - clock) / 1.6)
            puff = 1 + 0.35 * sin(min(1, p) * .pi)
        }
        let c = Float(clock - actor.chompStart)
        if c < 0.3 { puff *= 1 + 0.1 * sin(c / 0.3 * .pi) }
        actor.shaper.scale = actor.fish.bodyShape.scale3D * Self.fishScale * puff

        // The tail beats faster when it swims faster (slow at night).
        let traits = actor.fish.traits
        let base = max(traits.swim.speed, 0.01)
        actor.playback?.speed = traits.animationSpeed * (night ? 0.4 : 1) * (0.6 + min(1.2, speed / base))

        // Tell Home where it is.
        let id = actor.fish.id
        let k = Self.cameraDistance / max(0.1, Self.cameraDistance - actor.position.z)
        tracker.positions[id] = screen(actor.root.position)
        tracker.depthScale[id] = CGFloat(k)
        tracker.radius[id] = CGFloat(0.075 * Self.fishScale / 0.6 * actor.fish.bodyShape.scale3D.x * k * pointsPerMetre)
        tracker.facingLeft[id] = cos(actor.yaw) < 0
    }

    // MARK: Helpers

    private var pointsPerMetre: Float { Float(viewSize.height) / Self.visibleHeight }

    /// A point in Home's 1194 × 834 space → the 3D tank, at the glass.
    private func world(design p: CGPoint) -> SIMD3<Float> {
        let x = p.x / Theme.designSize.width * viewSize.width - viewSize.width / 2
        let y = p.y / Theme.designSize.height * viewSize.height - viewSize.height / 2
        return SIMD3(Float(x) / pointsPerMetre, -Float(y) / pointsPerMetre, 0)
    }

    /// The 3D point at depth z that shows on screen at this design point.
    private func unproject(design p: CGPoint, z: Float) -> SIMD3<Float> {
        let atGlass = world(design: p)
        let k = (Self.cameraDistance - z) / Self.cameraDistance
        return SIMD3(atGlass.x * k, atGlass.y * k, z)
    }

    /// A point in the 3D tank → where it shows on screen.
    private func screen(_ p: SIMD3<Float>) -> CGPoint {
        let k = Self.cameraDistance / max(0.1, Self.cameraDistance - p.z)
        return CGPoint(x: viewSize.width / 2 + CGFloat(p.x * k * pointsPerMetre),
                       y: viewSize.height / 2 - CGFloat(p.y * k * pointsPerMetre))
    }

    /// The open water at a depth. Further back you see more of the tank, so
    /// it's wider and taller there; on screen it always stays above the sand
    /// and below the top buttons.
    private func limits(at z: Float) -> (x: Float, yMin: Float, yMax: Float) {
        let k = (Self.cameraDistance - z) / Self.cameraDistance
        let halfWidth = Float(viewSize.width) / pointsPerMetre / 2
        return (x: (halfWidth - 0.1) * k, yMin: -0.25 * k, yMax: 0.2 * k)
    }

    private func clampedToTank(_ p: SIMD3<Float>) -> SIMD3<Float> {
        let z = min(Self.front, max(Self.back, p.z))
        let l = limits(at: z)
        return SIMD3(min(l.x, max(-l.x, p.x)), min(l.yMax, max(l.yMin, p.y)), z)
    }

    private func randomSpot(for traits: Personality) -> SIMD3<Float> {
        let z = Float.random(in: traits.swim.depth.clamped(to: Self.back...Self.front))
        let l = limits(at: z)
        var x = Float.random(in: -l.x...l.x)
        if traits.likesEdges {
            x = (Bool.random() ? 1 : -1) * l.x * Float.random(in: 0.75...1)
        }
        return SIMD3(x, Float.random(in: l.yMin...l.yMax), z)
    }

    /// The shortest way to turn from angle b to angle a (−π…π).
    private func angleDiff(_ a: Float, _ b: Float) -> Float {
        var d = (a - b).truncatingRemainder(dividingBy: 2 * .pi)
        if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
        return d
    }
}

private extension FishActor {
    func applyShape() { shaper.scale = fish.bodyShape.scale3D * TankStage.fishScale }
}

import Combine
import RealityKit
import SwiftUI

/// A small 3D stage for a creation: water-blue background, the same two
/// lights as the story fish, a pop-in, then simple life-like motion
/// (creatures swim on the spot, plants sway from the root, decorations drop
/// and bounce onto the sand). The real swim-wave shader comes next.
@MainActor
final class CreationStage {
    let view: ARView
    private let anchor = AnchorEntity(world: .zero)
    /// Spun by the child's finger; holds the creation.
    private let turntable = Entity()
    private let holder = Entity()
    private var model: ModelEntity?
    private var kind: CreationKind = .creature
    private var time: Float = 0
    private var bornAt: Float = 0
    private var update: (any Cancellable)?

    /// Extra turn from dragging (radians).
    var userYaw: Float = 0
    /// Tip up or down from dragging (radians).
    var userPitch: Float = 0
    /// 1 = normal; bigger comes closer.
    var zoom: Float = 1
    /// The slow turn to show it off. Off when the child spins it themself.
    var showsOff = true
    private let camera = PerspectiveCamera()

    init() {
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
        anchor.addChild(turntable)
        turntable.position = [0, -0.15, 0]
        turntable.addChild(holder)

        camera.camera.fieldOfViewInDegrees = 30
        camera.position = [0, 0, 0.8]
        anchor.addChild(camera)

        let key = DirectionalLight()
        key.light.intensity = 2800
        key.look(at: .zero, from: [0.25, 0.5, 0.6], relativeTo: nil)
        anchor.addChild(key)
        let fill = DirectionalLight()
        fill.light.intensity = 1400
        fill.look(at: .zero, from: [-0.4, -0.25, 0.5], relativeTo: nil)
        anchor.addChild(fill)

        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            MainActor.assumeIsolated { self?.tick(Float(event.deltaTime)) }
        }
    }

    /// Replaces whatever is on the stage and plays the "comes alive" pop-in.
    func show(_ newModel: ModelEntity, kind: CreationKind) {
        model?.removeFromParent()
        model = newModel
        self.kind = kind
        holder.addChild(newModel)
        replay()
    }

    func replay() {
        bornAt = time
        tick(0)
    }

    func clear() {
        model?.removeFromParent()
        model = nil
    }

    private func tick(_ dt: Float) {
        time += dt
        let age = time - bornAt
        let t = time

        // Pop-in: grow with a little overshoot over 0.6 s.
        let grow = min(1, age / 0.6)
        let pop = grow < 1 ? 1 - pow(1 - grow, 3) * cos(grow * 7) : 1
        var y: Float = 0
        var tilt = simd_quatf(angle: 0, axis: [0, 0, 1])
        var yaw: Float = userYaw

        switch kind {
        case .creature:
            // Swim on the spot: a gentle wiggle, bob and slow turn to show it off.
            yaw += (showsOff ? sin(t * 0.6) * 0.6 : 0) + sin(t * 6) * 0.08
            y = 0.05 + sin(t * 1.6) * 0.012
            tilt = simd_quatf(angle: sin(t * 1.6 + 0.8) * 0.06, axis: [0, 0, 1])
        case .plant:
            // Rooted at the bottom; the top sways in the current.
            tilt = simd_quatf(angle: sin(t * 1.3) * 0.1 + sin(t * 2.7) * 0.03, axis: [0, 0, 1])
            yaw += sin(t * 0.4) * 0.5
        case .decoration:
            // Drops in and bounces once on the sand, then sits still.
            let fall = min(1, age / 0.9)
            y = fall < 1 ? 0.25 * abs(cos(fall * .pi * 1.5)) * (1 - fall) : 0
            yaw += sin(t * 0.4) * 0.4
        }

        let s = max(0.01, kind == .decoration ? 1 : pop)
        holder.scale = [s, s, s]
        holder.position = [0, y, 0]
        holder.orientation = tilt
        turntable.orientation = simd_quatf(angle: userPitch, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0])
        camera.position = [0, 0, 0.8 / max(0.4, zoom)]
    }
}

/// Shows a `CreationStage` in SwiftUI.
struct CreationStageView: UIViewRepresentable {
    let stage: CreationStage

    func makeUIView(context: Context) -> ARView { stage.view }
    func updateUIView(_ view: ARView, context: Context) {}
}

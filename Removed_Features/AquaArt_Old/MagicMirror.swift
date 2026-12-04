import RealityKit
import SwiftUI

/// A round "bubble" window with the 3D fish slowly turning in it, wearing
/// whatever the child has painted so far. Tap it to look closer.
struct MagicMirror: View, Equatable {
    let fish: Fish
    var size: CGFloat = 150
    var onTap: () -> Void

    /// Only redraw when the painting really changes, not on every finger move.
    static func == (a: MagicMirror, b: MagicMirror) -> Bool {
        a.fish == b.fish && a.size == b.size
    }

    /// Changes whenever the painting changes, so the mirror can "boing".
    private var changeToken: Int {
        var hasher = Hasher()
        hasher.combine(fish.paint)
        hasher.combine(fish.strokes?.count)
        hasher.combine(fish.hasOutline)
        return hasher.finalize()
    }

    var body: some View {
        Button(action: onTap) {
            ZStack {
                // Water inside the bubble
                Circle()
                    .fill(RadialGradient(colors: [Theme.paleWater, Theme.waterMid],
                                         center: .init(x: 0.4, y: 0.35), startRadius: 4, endRadius: size * 0.6))
                MirrorFish3D(fish: fish)
                    .clipShape(Circle())
                // Glossy bubble shine
                Ellipse()
                    .fill(.white.opacity(0.55))
                    .frame(width: size * 0.28, height: size * 0.11)
                    .rotationEffect(.degrees(-35))
                    .offset(x: -size * 0.24, y: -size * 0.3)
                Circle()
                    .strokeBorder(Theme.cream, lineWidth: Theme.outline)
            }
            .frame(width: size, height: size)
            .overlay(alignment: .bottom) {
                Text("Magic mirror")
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.sunshine))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                    .offset(y: 10)
            }
        }
        .buttonStyle(.plain)
        // A happy "boing" each time a new colour or stroke appears on the 3D fish.
        .keyframeAnimator(initialValue: 1.0, trigger: changeToken) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1.12, duration: 0.15)
                SpringKeyframe(1.0, duration: 0.45, spring: .bouncy)
            }
        }
        .accessibilityLabel("Magic mirror: \(fish.name) in 3D")
        .accessibilityHint("Tap to look closer and spin \(fish.name) around")
    }
}

/// The 3D fish on a turntable, re-skinned whenever the painting changes.
private struct MirrorFish3D: UIViewRepresentable {
    var fish: Fish

    func makeCoordinator() -> Fish3DStage { Fish3DStage() }

    func makeUIView(context: Context) -> ARView {
        let view = Fish3DStage.makeARView()
        // The mirror is small: a 540 × 460 skin is plenty and 4× quicker.
        context.coordinator.skinScale = 2
        context.coordinator.install(in: view, swaying: false)
        context.coordinator.startTurntable()
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.setShape(fish.bodyShape)
        context.coordinator.setSkin(for: fish, sad: false)
    }
}

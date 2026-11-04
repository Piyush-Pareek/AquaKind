

import RealityKit
import SwiftUI

/// "See me in 3D": Bubbles full screen. Drag to spin him all the way round,
/// pinch to zoom, double-tap to reset. He turns slowly on his own until touched.
struct Fish3DViewer: View {
    let fish: Fish
    @Environment(\.dismiss) private var dismiss

    @State private var yaw: Float = 0
    @State private var pitch: Float = 0
    @State private var zoom: Float = 1.3
    @State private var dragStart: (yaw: Float, pitch: Float)?
    @State private var zoomStart: Float?
    @State private var autoTurn = true

    /// One slow turn every 12 seconds while nobody is touching.
    private func autoYaw(at date: Date) -> Float {
        guard autoTurn else { return 0 }
        let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 12)
        return Float(t / 12) * 2 * .pi
    }

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()

            TimelineView(.animation(paused: !autoTurn)) { timeline in
                Fish3DOrbitView(fish: fish, yaw: yaw + autoYaw(at: timeline.date), pitch: pitch, zoom: zoom)
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(spinGesture)
            .simultaneousGesture(zoomGesture)
            .onTapGesture(count: 2) {
                withAnimation(.easeInOut) { yaw = 0; pitch = 0; zoom = 1.3; autoTurn = true }
            }

            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 56, height: 56)
                            .background(Circle().fill(Theme.cream))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                            .background(Circle().fill(Theme.ink).offset(y: 5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to the tank")
                    Text("\(fish.name) in 3D").font(Theme.font(32)).foregroundStyle(Theme.ink)
                    Spacer()
                }
                Spacer()
                HintChip(text: "Drag to spin \(fish.name) · Pinch to zoom · Double-tap to reset")
            }
            .padding(28)
        }
        .statusBarHidden()
    }

    private var spinGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                if dragStart == nil {
                    // Keep wherever the slow auto-turn had got to, then stop it.
                    yaw += autoYaw(at: .now)
                    autoTurn = false
                    dragStart = (yaw, pitch)
                }
                guard let start = dragStart else { return }
                yaw = start.yaw + Float(value.translation.width) * 0.012
                pitch = min(1.2, max(-1.2, start.pitch + Float(value.translation.height) * 0.008))
            }
            .onEnded { _ in dragStart = nil }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if zoomStart == nil { zoomStart = zoom }
                zoom = min(2.6, max(0.7, (zoomStart ?? 1.3) * Float(value.magnification)))
            }
            .onEnded { _ in zoomStart = nil }
    }
}

/// The RealityKit view for the viewer: same stage as the tank, but no sway,
/// and the fish is turned by the child's fingers.
private struct Fish3DOrbitView: UIViewRepresentable {
    var fish: Fish
    var yaw: Float
    var pitch: Float
    var zoom: Float

    func makeCoordinator() -> Fish3DStage { Fish3DStage() }

    func makeUIView(context: Context) -> ARView {
        let view = Fish3DStage.makeARView()
        context.coordinator.install(in: view, swaying: false)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.setSkin(for: fish, sad: false)
        context.coordinator.setOrbit(yaw: yaw, pitch: pitch, zoom: zoom)
    }
}

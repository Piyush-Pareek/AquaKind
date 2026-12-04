import RealityKit
import SwiftUI

/// "See my fish in 3D": any of the child's fish, full screen. Drag to spin it
/// all the way round, pinch to zoom in close or out, double-tap to reset.
/// The arrows (or a name at the bottom) bring the next fish.
struct Fish3DViewer: View {
    let fishes: [Fish]
    @Environment(\.dismiss) private var dismiss

    @State private var index: Int
    @State private var yaw: Float = 0
    @State private var pitch: Float = 0
    @State private var zoom: Float = 1.3
    @State private var dragStart: (yaw: Float, pitch: Float)?
    @State private var zoomStart: Float?
    @State private var autoTurn = true

    init(fishes: [Fish], startAt id: Fish.ID? = nil) {
        self.fishes = fishes
        _index = State(initialValue: fishes.firstIndex { $0.id == id } ?? 0)
    }

    /// Just one fish (the Magic mirror in Aqua Art).
    init(fish: Fish) {
        self.init(fishes: [fish])
    }

    private var fish: Fish {
        fishes.indices.contains(index) ? fishes[index] : (fishes.first ?? .newBubbles())
    }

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
                if fish.isDrawn, let art = fish.art {
                    // A fish the child drew: their picture with a little thickness.
                    Creation3DView(art: art, face: fish.face, yaw: yaw + autoYaw(at: timeline.date),
                                   pitch: pitch, zoom: zoom / 1.3, showsOff: false)
                } else {
                    Fish3DOrbitView(fish: fish, yaw: yaw + autoYaw(at: timeline.date), pitch: pitch, zoom: zoom)
                }
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(spinGesture)
            .simultaneousGesture(zoomGesture)
            .onTapGesture(count: 2) { resetView() }

            if fishes.count > 1 {
                HStack {
                    arrow("chevron.left", label: "Previous fish") { show(index - 1) }
                    Spacer()
                    arrow("chevron.right", label: "Next fish") { show(index + 1) }
                }
                .padding(.horizontal, 28)
            }

            VStack {
                HStack(spacing: 14) {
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
                    .accessibilityLabel("Back")
                    Text("\(fish.name) in 3D").font(Theme.font(32)).foregroundStyle(Theme.ink)
                    Text("\(fish.traits.emoji) \(fish.traits.title)")
                        .font(Theme.font(17, .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(Capsule().fill(Theme.lemon))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                    Spacer()
                }
                Spacer()
                if fishes.count > 1 { fishPicker }
                HintChip(text: "Drag to spin \(fish.name) · Pinch to zoom · Double-tap to reset")
            }
            .padding(28)
        }
        .statusBarHidden()
    }

    // MARK: Choosing a fish

    private var fishPicker: some View {
        HStack(spacing: 10) {
            ForEach(Array(fishes.enumerated()), id: \.element.id) { i, f in
                Button { show(i) } label: {
                    Text(f.name)
                        .font(Theme.font(18))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18)
                        .frame(height: 46)
                        .background(Capsule().fill(i == index ? Theme.sunshine : Theme.cream))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(i == index ? .isSelected : [])
            }
        }
        .padding(.bottom, 8)
    }

    private func arrow(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Theme.cream))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                .background(Circle().fill(Theme.ink).offset(y: 5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func show(_ i: Int) {
        guard !fishes.isEmpty else { return }
        let next = (i + fishes.count) % fishes.count
        guard next != index else { return }
        index = next
        resetView()
    }

    private func resetView() {
        withAnimation(.easeInOut) { yaw = 0; pitch = 0; zoom = 1.3; autoTurn = true }
    }

    // MARK: Gestures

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
struct Fish3DOrbitView: UIViewRepresentable {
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
        context.coordinator.setShape(fish.bodyShape)
        context.coordinator.setSkin(for: fish, sad: false)
        context.coordinator.setOrbit(yaw: yaw, pitch: pitch, zoom: zoom)
    }
}

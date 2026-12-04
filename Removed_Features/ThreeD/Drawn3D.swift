import RealityKit
import SwiftUI
import UIKit

// A fish (or plant, or decoration) the child drew, seen in 3D: their exact
// picture with a little thickness and a soft rounded edge, like a painted
// wooden toy, so they can spin it round. It still swims flat in the tank.

extension RGBAImage {
    /// Premultiplied sRGB pixels of a picture.
    init?(cgImage cg: CGImage) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        self.init(width: w, height: h, pixels: pixels)
    }
}

@MainActor
enum Drawn3D {
    private static var cache: [Int: CreationPipeline.Output] = [:]

    /// The 3D shape and skin for a saved cut-out (built once, off the main thread).
    static func output(art: Data, face: FishFace?, kind: CreationKind) async -> CreationPipeline.Output? {
        var hasher = Hasher()
        hasher.combine(art)
        hasher.combine(face)
        hasher.combine(kind)
        let key = hasher.finalize()
        if let hit = cache[key] { return hit }

        guard let cg = DrawnFace.baked(png: art, face: face), let image = RGBAImage(cgImage: cg) else { return nil }
        let snapshot = CreationSnapshot(art: image, origin: .zero, scale: 1, fill: middleColour(of: image))
        let made = await Task.detached(priority: .userInitiated) {
            CreationPipeline.run(snapshot, kind: kind, style: .toy, nose: nil)
        }.value
        guard let made else { return nil }
        if cache.count > 12 { cache.removeAll() }
        cache[key] = made
        return made
    }

    /// The colour in the middle of the picture (shows only in tiny gaps).
    private static func middleColour(of image: RGBAImage) -> SIMD3<UInt8> {
        let o = ((image.height / 2) * image.width + image.width / 2) * 4
        let a = max(1, Int(image.pixels[o + 3]))
        func un(_ v: UInt8) -> UInt8 { UInt8(min(255, Int(v) * 255 / a)) }
        return a < 20 ? [255, 255, 255] : [un(image.pixels[o]), un(image.pixels[o + 1]), un(image.pixels[o + 2])]
    }
}

/// The RealityKit view of a drawn creation. Turn it with `yaw` / `pitch`.
struct Creation3DView: UIViewRepresentable {
    var art: Data
    var face: FishFace? = nil
    var kind: CreationKind = .creature
    var yaw: Float = 0
    var pitch: Float = 0
    var zoom: Float = 1
    /// Its own slow turn (off when the child is spinning it).
    var showsOff = true

    final class Coordinator {
        let stage = CreationStage()
        var key: Int?
        var task: Task<Void, Never>?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARView { context.coordinator.stage.view }

    func updateUIView(_ view: ARView, context: Context) {
        let c = context.coordinator
        c.stage.userYaw = yaw
        c.stage.userPitch = pitch
        c.stage.zoom = zoom
        c.stage.showsOff = showsOff

        var hasher = Hasher()
        hasher.combine(art)
        hasher.combine(face)
        hasher.combine(kind)
        let key = hasher.finalize()
        guard c.key != key else { return }
        c.key = key
        c.task?.cancel()
        let art = art, face = face, kind = kind
        c.task = Task { @MainActor in
            guard let output = await Drawn3D.output(art: art, face: face, kind: kind), !Task.isCancelled,
                  let model = try? await CreationEntityBuilder.makeModel(output, size: 0.3),
                  !Task.isCancelled else { return }
            c.stage.show(model, kind: kind)
        }
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.task?.cancel()
    }
}

/// Any fish in 3D that the child can spin with a finger: an outline fish on
/// the real 3D fish, a drawn one as their picture with thickness.
struct Spinnable3DFish: View {
    var fish: Fish

    @State private var yaw: Float = 0
    @State private var pitch: Float = 0
    @State private var dragStart: (yaw: Float, pitch: Float)?
    @State private var autoTurn = true

    var body: some View {
        TimelineView(.animation(paused: !autoTurn || fish.isDrawn)) { timeline in
            let auto = autoTurn && !fish.isDrawn ? Self.autoYaw(at: timeline.date) : 0
            Group {
                if fish.isDrawn, let art = fish.art {
                    Creation3DView(art: art, face: fish.face, yaw: yaw, pitch: pitch, zoom: 1.15, showsOff: autoTurn)
                } else {
                    Fish3DOrbitView(fish: fish, yaw: yaw + auto, pitch: pitch, zoom: 1.3)
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if dragStart == nil {
                        if autoTurn && !fish.isDrawn { yaw += Self.autoYaw(at: .now) }
                        autoTurn = false
                        dragStart = (yaw, pitch)
                    }
                    guard let start = dragStart else { return }
                    yaw = start.yaw + Float(value.translation.width) * 0.012
                    pitch = min(1.0, max(-1.0, start.pitch + Float(value.translation.height) * 0.008))
                }
                .onEnded { _ in dragStart = nil }
        )
        .onTapGesture(count: 2) {
            withAnimation(.easeInOut) { yaw = 0; pitch = 0; autoTurn = true }
        }
        .accessibilityLabel("\(fish.name) in 3D. Drag to spin.")
    }

    private static func autoYaw(at date: Date) -> Float {
        let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 12)
        return Float(t / 12) * 2 * .pi
    }
}

/// Full screen: something the child drew, in 3D. Drag to spin, pinch to zoom.
struct Creation3DViewer: View {
    var art: Data
    var face: FishFace? = nil
    var kind: CreationKind = .creature
    var title: String

    @Environment(\.dismiss) private var dismiss
    @State private var yaw: Float = 0
    @State private var pitch: Float = 0
    @State private var zoom: Float = 1
    @State private var dragStart: (yaw: Float, pitch: Float)?
    @State private var zoomStart: Float?
    @State private var spun = false

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            Creation3DView(art: art, face: face, kind: kind, yaw: yaw, pitch: pitch, zoom: zoom, showsOff: !spun)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            if dragStart == nil { dragStart = (yaw, pitch); spun = true }
                            guard let start = dragStart else { return }
                            yaw = start.yaw + Float(value.translation.width) * 0.012
                            pitch = min(1.0, max(-1.0, start.pitch + Float(value.translation.height) * 0.008))
                        }
                        .onEnded { _ in dragStart = nil }
                )
                .simultaneousGesture(
                    MagnifyGesture()
                        .onChanged { value in
                            if zoomStart == nil { zoomStart = zoom }
                            zoom = min(2.2, max(0.6, (zoomStart ?? 1) * Float(value.magnification)))
                        }
                        .onEnded { _ in zoomStart = nil }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.easeInOut) { yaw = 0; pitch = 0; zoom = 1; spun = false }
                }
            VStack {
                HStack(spacing: 14) {
                    BackCircleButton(label: "Back") { dismiss() }
                    Text(title).font(Theme.font(32)).foregroundStyle(Theme.ink)
                    Spacer()
                }
                Spacer()
                HintChip(text: "Drag to spin · Pinch to zoom · Double-tap to reset")
            }
            .padding(28)
        }
        .statusBarHidden()
    }
}

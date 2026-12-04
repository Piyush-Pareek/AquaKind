import SwiftUI
import UIKit

/// The real eyes and mouth over a drawn fish, laid out on its picture.
/// Put it as an overlay on the picture (same frame), *before* any swim
/// distortion, so the face moves with the body.
struct DrawnFaceView: View {
    var face: FishFace
    var size: CGSize
    var time: Double
    /// Different fish blink at different moments.
    var seed: Double = 0
    /// Where the eyes look, -1…1 (0 = straight ahead).
    var look: CGPoint = .zero

    var body: some View {
        let blink = Self.blink(at: time, seed: seed)
        ZStack(alignment: .topLeading) {
            ForEach(face.parts) { part in
                let d = part.size * size.height
                Group {
                    switch part.kind {
                    case .eye: FishEyeView(diameter: d, blink: blink, look: look)
                    case .mouth: FishMouthView(width: d, open: Self.mouthOpen(at: time, seed: seed))
                    }
                }
                .position(x: part.x * size.width, y: part.y * size.height)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    /// 0 open … 1 shut: a quick blink every few seconds.
    static func blink(at t: Double, seed: Double) -> CGFloat {
        let period = 3.6 + (seed.truncatingRemainder(dividingBy: 1)) * 1.4
        let p = (t + seed * 7).truncatingRemainder(dividingBy: period)
        guard p >= 0, p < 0.18 else { return 0 }
        return CGFloat(sin(p / 0.18 * .pi))
    }

    /// The mouth opens a little now and then, like it's gulping water.
    static func mouthOpen(at t: Double, seed: Double) -> CGFloat {
        let s = sin((t + seed * 5) * 1.7)
        return CGFloat(max(0, s - 0.55) / 0.45)
    }
}

/// A shiny cartoon eye: white, a big pupil looking forward, a glint.
struct FishEyeView: View {
    var diameter: CGFloat
    /// 0 open … 1 shut.
    var blink: CGFloat = 0
    var look: CGPoint = .zero

    var body: some View {
        let d = diameter
        ZStack {
            Circle().fill(.white)
            Circle()
                .fill(Theme.ink)
                .frame(width: d * 0.56, height: d * 0.56)
                .offset(x: d * (0.1 + 0.08 * look.x), y: d * 0.08 * look.y)
            Circle()
                .fill(.white)
                .frame(width: d * 0.2, height: d * 0.2)
                .offset(x: d * 0.02, y: -d * 0.12)
            Circle().strokeBorder(Theme.ink, lineWidth: max(1.5, d * 0.08))
        }
        .frame(width: d, height: d)
        // The eyelid comes down: squash, with a line where it closes.
        .scaleEffect(x: 1, y: max(0.08, 1 - blink))
        .overlay {
            if blink > 0.7 {
                Capsule().fill(Theme.ink).frame(width: d * 0.9, height: max(2, d * 0.1))
            }
        }
        .shadow(color: .black.opacity(0.18), radius: d * 0.05, y: d * 0.04)
    }
}

/// A little side-on smile; it opens into an "o" now and then.
struct FishMouthView: View {
    var width: CGFloat
    var open: CGFloat = 0

    var body: some View {
        let w = width
        ZStack {
            if open > 0.05 {
                Ellipse()
                    .fill(Color(hex: 0x7A1F2B))
                    .overlay(Ellipse().strokeBorder(Theme.ink, lineWidth: max(1.5, w * 0.09)))
                    .frame(width: w * 0.42, height: w * 0.42 * open)
                    .offset(x: w * 0.12, y: w * 0.04)
            } else {
                Smile()
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: max(2, w * 0.13), lineCap: .round))
                    .frame(width: w * 0.7, height: w * 0.34)
            }
        }
        .frame(width: w, height: w * 0.6)
    }

    nonisolated private struct Smile: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.1))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.25),
                           control: CGPoint(x: r.midX - r.width * 0.05, y: r.maxY + r.height * 0.4))
            return p
        }
    }
}

enum DrawnFace {
    /// The picture with its eyes and mouth painted on (eyes open), for the
    /// 3D model's skin, where they can't blink.
    static func baked(png: Data, face: FishFace?) -> CGImage? {
        guard let image = UIImage(data: png), let cg = image.cgImage else { return nil }
        guard let face, !face.isEmpty else { return cg }
        let size = CGSize(width: cg.width, height: cg.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let ink = UIColor(Theme.ink)
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIImage(cgImage: cg).draw(in: CGRect(origin: .zero, size: size))
            let ctx = context.cgContext
            for part in face.parts {
                let c = CGPoint(x: part.x * size.width, y: part.y * size.height)
                let d = part.size * size.height
                switch part.kind {
                case .eye:
                    let r = CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
                    ctx.setFillColor(UIColor.white.cgColor)
                    ctx.fillEllipse(in: r)
                    ctx.setFillColor(ink.cgColor)
                    let pd = d * 0.56
                    ctx.fillEllipse(in: CGRect(x: c.x + d * 0.1 - pd / 2, y: c.y - pd / 2, width: pd, height: pd))
                    ctx.setFillColor(UIColor.white.cgColor)
                    let gd = d * 0.2
                    ctx.fillEllipse(in: CGRect(x: c.x + d * 0.02 - gd / 2, y: c.y - d * 0.12 - gd / 2, width: gd, height: gd))
                    ctx.setStrokeColor(ink.cgColor)
                    ctx.setLineWidth(max(1.5, d * 0.08))
                    ctx.strokeEllipse(in: r.insetBy(dx: d * 0.04, dy: d * 0.04))
                case .mouth:
                    let w = d * 0.7, h = d * 0.34
                    let r = CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)
                    let path = UIBezierPath()
                    path.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.1))
                    path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.25),
                                      controlPoint: CGPoint(x: r.midX - r.width * 0.05, y: r.maxY + r.height * 0.4))
                    path.lineWidth = max(2, d * 0.13)
                    path.lineCapStyle = .round
                    ink.setStroke()
                    path.stroke()
                }
            }
        }
        return rendered.cgImage
    }
}

/// The face on a drawn fish that the child can set up: drag any eye or the
/// mouth to move just that one, pinch it to make just that one bigger or
/// smaller. Eyes and mouth are separate pieces: nothing moves together.
struct EditableFaceView: View {
    @Binding var face: FishFace
    var size: CGSize
    var time: Double
    /// Which parts show (eyes and mouth can each be switched off).
    var shows: (FishFace.Part) -> Bool = { _ in true }
    /// A finger is on a part (so the picture can hold still).
    var onTouching: (Bool) -> Void = { _ in }

    @State private var active: FishFace.Part.ID?
    @State private var dragStart: [FishFace.Part.ID: CGPoint] = [:]
    @State private var sizeStart: [FishFace.Part.ID: Double] = [:]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(face.parts.filter(shows)) { part in
                partView(part)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(.named("editFace"))
    }

    private func partView(_ part: FishFace.Part) -> some View {
        let d = part.size * size.height
        let isActive = active == part.id
        return Group {
            switch part.kind {
            case .eye: FishEyeView(diameter: d, blink: isActive ? 0 : DrawnFaceView.blink(at: time, seed: 0))
            case .mouth: FishMouthView(width: d, open: isActive ? 0 : DrawnFaceView.mouthOpen(at: time, seed: 0))
            }
        }
        .padding(14)
        .overlay {
            if isActive {
                Circle().strokeBorder(Theme.sunshine, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
            }
        }
        .contentShape(Circle())
        .position(x: part.x * size.width, y: part.y * size.height)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("editFace"))
                .onChanged { value in
                    touch(part.id)
                    if dragStart[part.id] == nil { dragStart[part.id] = CGPoint(x: part.x, y: part.y) }
                    guard let start = dragStart[part.id] else { return }
                    update(part.id) {
                        $0.x = min(1, max(0, start.x + value.translation.width / max(1, size.width)))
                        $0.y = min(1, max(0, start.y + value.translation.height / max(1, size.height)))
                    }
                }
                .onEnded { _ in
                    dragStart[part.id] = nil
                    release()
                }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    touch(part.id)
                    if sizeStart[part.id] == nil { sizeStart[part.id] = part.size }
                    let start = sizeStart[part.id] ?? part.size
                    update(part.id) { $0.size = min(0.45, max(0.05, start * value.magnification)) }
                }
                .onEnded { _ in
                    sizeStart[part.id] = nil
                    release()
                }
        )
        .accessibilityLabel(part.kind == .eye ? "Eye. Drag to move, pinch to resize." : "Mouth. Drag to move, pinch to resize.")
    }

    private func touch(_ id: FishFace.Part.ID) {
        if active != id { active = id; onTouching(true) }
    }

    private func release() {
        guard dragStart.isEmpty, sizeStart.isEmpty else { return }
        active = nil
        onTouching(false)
    }

    private func update(_ id: FishFace.Part.ID, _ change: (inout FishFace.Part) -> Void) {
        guard let i = face.parts.firstIndex(where: { $0.id == id }) else { return }
        change(&face.parts[i])
    }
}

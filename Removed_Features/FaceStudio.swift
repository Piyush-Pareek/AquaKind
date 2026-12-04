import SwiftUI

/// After a fish is drawn: it gets real eyes that blink and a smile. They're
/// already placed where a fish has them. The child can drag them, pinch one
/// to make it bigger or smaller, add more, or take them off (if they drew
/// their own). We never have to ask "did you draw eyes?".
struct FaceStudio: View {
    let art: Data
    /// Width ÷ height of the picture.
    let aspect: Double
    @Binding var face: FishFace
    var onBack: () -> Void
    var onNext: () -> Void

    @State private var selected: FishFace.Part.ID?
    @State private var dragStart: [FishFace.Part.ID: CGPoint] = [:]
    @State private var sizeStart: [FishFace.Part.ID: Double] = [:]

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(spacing: 16) {
                StudioTopBar(title: "Give it a face", step: "1 Draw · 2 Face · 3 Name", onBack: onBack)
                HStack(alignment: .top, spacing: 18) {
                    page
                    side
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
    }

    // MARK: The fish, with its face

    private var page: some View {
        GeometryReader { geo in
            let fit = min(geo.size.width * 0.8 / aspect, geo.size.height * 0.75)
            let size = CGSize(width: fit * aspect, height: fit)
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    if let image = ArtImageCache.image(art) {
                        image.resizable().interpolation(.high).frame(width: size.width, height: size.height)
                    }
                    ForEach(face.parts) { part in
                        partView(part, in: size, time: t)
                    }
                }
                .frame(width: size.width, height: size.height)
                .coordinateSpace(.named("face"))
            }
            .frame(width: size.width, height: size.height)
            .position(x: geo.size.width / 2, y: geo.size.height / 2 + 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.ink).offset(y: 8))
        .guideTarget("artFish")
        .overlay(alignment: .topLeading) {
            TalkingBubble(line: StoryLine(text: face.isEmpty
                                          ? "No face? That's fine if you drew your own!"
                                          : "Drag my eyes and smile! Pinch one to change its size.",
                                          feeling: .excited))
                .frame(maxWidth: 460, alignment: .leading)
                .padding(.leading, 26)
                .padding(.top, 22)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { selected = nil }
    }

    @ViewBuilder
    private func partView(_ part: FishFace.Part, in size: CGSize, time t: Double) -> some View {
        let d = part.size * size.height
        let isFirstEye = part.id == face.parts.first(where: { $0.kind == .eye })?.id
        Group {
            switch part.kind {
            case .eye: FishEyeView(diameter: d, blink: DrawnFaceView.blink(at: t, seed: 0))
            case .mouth: FishMouthView(width: d, open: DrawnFaceView.mouthOpen(at: t, seed: 0))
            }
        }
        .padding(10)
        .overlay {
            if selected == part.id {
                Circle().strokeBorder(Theme.sunshine, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
            }
        }
        .contentShape(Circle())
        .modifier(OptionalGuideTarget(name: isFirstEye ? "artFaceEye" : nil))
        .position(x: part.x * size.width, y: part.y * size.height)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("face"))
                .onChanged { value in
                    selected = part.id
                    if dragStart[part.id] == nil { dragStart[part.id] = CGPoint(x: part.x, y: part.y) }
                    guard let start = dragStart[part.id] else { return }
                    update(part.id) {
                        $0.x = min(1, max(0, start.x + value.translation.width / size.width))
                        $0.y = min(1, max(0, start.y + value.translation.height / size.height))
                    }
                }
                .onEnded { _ in dragStart[part.id] = nil }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    selected = part.id
                    if sizeStart[part.id] == nil { sizeStart[part.id] = part.size }
                    let start = sizeStart[part.id] ?? part.size
                    update(part.id) { $0.size = min(0.45, max(0.05, start * value.magnification)) }
                }
                .onEnded { _ in sizeStart[part.id] = nil }
        )
        .accessibilityLabel(part.kind == .eye ? "Eye. Drag to move." : "Mouth. Drag to move.")
    }

    private func update(_ id: FishFace.Part.ID, _ change: (inout FishFace.Part) -> Void) {
        guard let i = face.parts.firstIndex(where: { $0.id == id }) else { return }
        change(&face.parts[i])
    }

    // MARK: Buttons

    private var side: some View {
        VStack(spacing: 12) {
            sideButton("Add an eye", "eye.fill") { add(.eye) }
            sideButton("Add a smile", "mouth.fill") { add(.mouth) }
            sideButton(selectedTitle, "minus.circle.fill", enabled: !face.isEmpty) { remove() }
            Spacer(minLength: 8)
            Button(action: onNext) {
                Label("Next: name it", systemImage: "arrow.right")
            }
            .buttonStyle(.chunky)
            .guideTarget("artNext")
        }
        .frame(width: 210)
        .frame(maxHeight: .infinity)
    }

    private var selectedTitle: String {
        guard let selected, let part = face.parts.first(where: { $0.id == selected }) else {
            return "I drew my own face"
        }
        return part.kind == .eye ? "Take this eye off" : "Take the smile off"
    }

    private func sideButton(_ title: String, _ symbol: String, enabled: Bool = true,
                            action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { action() }
        } label: {
            Label(title, systemImage: symbol)
                .font(Theme.font(17, .bold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.cream))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }

    private func add(_ kind: FishFace.Kind) {
        let eyes = face.parts.filter { $0.kind == .eye }
        let base = eyes.first?.size ?? 0.16
        // A second eye goes just behind the first; anything else near the middle.
        let x = kind == .eye ? (eyes.last.map { $0.x - base * 0.9 / max(0.3, aspect) } ?? 0.75) : 0.9
        let y = kind == .eye ? (eyes.last?.y ?? 0.4) : 0.6
        let part = FishFace.Part(kind: kind, x: min(0.97, max(0.03, x)), y: y, size: base)
        face.parts.append(part)
        selected = part.id
    }

    /// Takes off the chosen part, or (nothing chosen) the whole face.
    private func remove() {
        if let selected {
            face.parts.removeAll { $0.id == selected }
            self.selected = nil
        } else {
            face.parts.removeAll()
        }
    }
}

/// `.guideTarget` only when there's a name.
private struct OptionalGuideTarget: ViewModifier {
    var name: String?
    func body(content: Content) -> some View {
        if let name { content.guideTarget(name) } else { content }
    }
}

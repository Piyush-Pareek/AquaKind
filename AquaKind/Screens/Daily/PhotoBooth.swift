import AVFoundation
import CoreImage
import PhotosUI
import CoreImage.CIFilterBuiltins
import SwiftUI
import Vision

/// Photo booth: you, with YOUR aquarium behind you. The iPad cuts you out of
/// the camera picture and puts your tank behind you, and your fish swim
/// around you. Pick a pose and they swim into it: a heart around your face,
/// a crown circling your head, a kiss on the cheek, cool goggles for all.
/// Drag a fish anywhere, tap it to make it flip. 3-2-1… snap! It goes in the
/// Scrapbook, and never leaves this iPad.
struct PhotoBooth: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss

    @State private var camera = BoothCamera()
    @State private var pose = BoothPose.swim
    @State private var poseStart = Date.now
    @State private var previousPose = BoothPose.swim
    /// Fish the child dragged somewhere (in the picture's points).
    @State private var placed: [Fish.ID: CGPoint] = [:]
    @State private var flips: [Fish.ID: Date] = [:]
    @State private var countdown: Int?
    @State private var saved: UIImage?
    @State private var flashAt = Date.distantPast
    @State private var sceneSize: CGSize = .zero
    /// A photo picked from the library (when there's no camera, or for fun).
    @State private var pickedItem: PhotosPickerItem?

    private var fishes: [Fish] { Array(game.fishInTank.prefix(6)) }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            VStack(spacing: 14) {
                header
                GeometryReader { geo in
                    TimelineView(.animation) { timeline in
                        BoothScene(photo: camera.frame, background: camera.background, face: camera.face,
                                   fishes: fishes, pose: pose, previousPose: previousPose,
                                   poseAge: timeline.date.timeIntervalSince(poseStart),
                                   time: timeline.date.timeIntervalSinceReferenceDate, size: geo.size,
                                   placed: placed, flips: flips, now: timeline.date, live: true,
                                   onDrag: { id, p in placed[id] = p },
                                   onTap: { id in flips[id] = .now; SoundPlayer.shared.play(.whoosh, volume: 0.5) })
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white, lineWidth: 4))
                    .onAppear {
                        sceneSize = geo.size
                        camera.makeBackground(size: geo.size, game: game)
                    }
                    .onChange(of: geo.size) { _, size in sceneSize = size }
                }
                controls
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)

            if let countdown {
                Text("\(countdown)")
                    .font(Theme.font(170))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.ink, radius: 0, x: 5, y: 5)
                    .transition(.scale.combined(with: .opacity))
                    .id(countdown)
            }
            TimelineView(.animation) { timeline in
                let age = timeline.date.timeIntervalSince(flashAt)
                Color.white.opacity(age < 0.4 ? 0.9 * (1 - age / 0.4) : 0).ignoresSafeArea().allowsHitTesting(false)
            }
            if let saved { savedCard(saved) }
        }
        .foregroundStyle(Theme.ink)
        .statusBarHidden()
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    camera.usePhoto(image)
                }
            }
        }
    }

    private var header: some View {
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
            VStack(alignment: .leading, spacing: 0) {
                Text("Photo with my fish").font(Theme.font(32)).foregroundStyle(.white)
                Text(camera.message ?? pose.hint).font(Theme.font(16, .bold)).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            Text("Drag a fish · tap to flip")
                .font(Theme.font(15, .bold))
                .foregroundStyle(.white.opacity(0.8))
            // No camera (the Simulator), or just for fun: use a photo of you.
            PhotosPicker(selection: $pickedItem, matching: .images) {
                Label(camera.isPhoto ? "Another photo" : "Use a photo", systemImage: "photo.on.rectangle.angled")
                    .font(Theme.font(16, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(Capsule().fill(Theme.cream))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
            }
            if camera.isPhoto && camera.hasCamera {
                Button("Live camera") { Task { await camera.start() } }
                    .buttonStyle(.chunkySecondary)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    poseChips
                }
                .padding(.vertical, 4)
            }
            Button(action: startCountdown) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 84, height: 84)
                    .background(Circle().fill(Theme.alertRed))
                    .overlay(Circle().strokeBorder(.white, lineWidth: Theme.outline))
            }
            .buttonStyle(.plain)
            .disabled(countdown != nil)
            .accessibilityLabel("Take the photo")
        }
    }

    @ViewBuilder
    private var poseChips: some View {
            ForEach(BoothPose.allCases) { p in
                Button {
                    previousPose = pose
                    poseStart = .now
                    placed = [:]
                    withAnimation(.spring(duration: 0.3)) { pose = p }
                    SoundPlayer.shared.play(.bubble, volume: 0.5)
                } label: {
                    Text("\(p.emoji) \(p.title)")
                        .font(Theme.font(18, .bold))
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .background(Capsule().fill(pose == p ? Theme.sunshine : Theme.cream))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(pose == p ? .isSelected : [])
            }
    }

    private func startCountdown() {
        Task {
            for n in [3, 2, 1] {
                withAnimation(.spring(duration: 0.3)) { countdown = n }
                SoundPlayer.shared.play(.glass, volume: 0.6)
                try? await Task.sleep(for: .seconds(0.8))
            }
            withAnimation { countdown = nil }
            snap()
        }
    }

    /// Freezes the picture (you, your tank, your fish in their pose).
    private func snap() {
        SoundPlayer.shared.play(.camera)
        flashAt = .now
        let size = sceneSize == .zero ? CGSize(width: 1100, height: 640) : sceneSize
        let now = Date.now
        let picture = BoothScene(photo: camera.frame, background: camera.background, face: camera.face,
                                 fishes: fishes, pose: pose, previousPose: previousPose,
                                 poseAge: now.timeIntervalSince(poseStart), time: now.timeIntervalSinceReferenceDate,
                                 size: size, placed: placed, flips: flips, now: now, live: false,
                                 onDrag: { _, _ in }, onTap: { _ in })
            .overlay(alignment: .bottomTrailing) {
                Text("\(game.childName) & friends · \(now.formatted(date: .abbreviated, time: .omitted))")
                    .font(Theme.font(20))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.white.opacity(0.85)))
                    .padding(16)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))

        let renderer = ImageRenderer(content: picture)
        renderer.scale = 2
        guard let image = renderer.uiImage, let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        game.addPhoto(jpeg, title: "\(pose.emoji) Me and my fish")
        withAnimation(.spring(duration: 0.4)) { saved = image }
    }

    private func savedCard(_ image: UIImage) -> some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 760, maxHeight: 440)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                Text("Saved in your Scrapbook!").font(Theme.font(26))
                HStack(spacing: 14) {
                    Button("Take another") { withAnimation { saved = nil } }.buttonStyle(.chunkySecondary)
                    Button("Done") { dismiss() }.buttonStyle(.chunky)
                }
            }
            .padding(24)
            .chunkyCard(cornerRadius: 30, shadow: 8)
        }
        .transition(.opacity)
    }
}

// MARK: - Poses

enum BoothPose: String, CaseIterable, Identifiable {
    case swim, heart, crown, kiss, cool, party, rainbow, peekaboo, hug
    var id: String { rawValue }

    var title: String {
        switch self {
        case .swim: "Swim"
        case .heart: "Heart"
        case .crown: "Crown"
        case .kiss: "Kiss"
        case .cool: "Cool"
        case .party: "Party"
        case .rainbow: "Rainbow"
        case .peekaboo: "Peekaboo"
        case .hug: "Hug"
        }
    }

    var emoji: String {
        switch self {
        case .swim: "🐠"
        case .heart: "💗"
        case .crown: "👑"
        case .kiss: "😘"
        case .cool: "🕶️"
        case .party: "🎉"
        case .rainbow: "🌈"
        case .peekaboo: "🙈"
        case .hug: "🤗"
        }
    }

    var hint: String {
        switch self {
        case .swim: "Your fish swim all around you. Smile!"
        case .heart: "Your fish swim into a heart around your face."
        case .crown: "Your fish swim round your head like a crown!"
        case .kiss: "Turn your cheek… here comes a fishy kiss!"
        case .cool: "Sunglasses on, everyone. Look cool!"
        case .party: "Party time! Your fish dance all around you."
        case .rainbow: "Your fish ride a rainbow over your head!"
        case .peekaboo: "Peekaboo! Your fish peek up from the bottom."
        case .hug: "Group hug! Your fish snuggle up on your shoulders."
        }
    }
}

/// The whole booth picture: you (cut out), your tank behind you, your fish
/// in front. Used live, and again (frozen) for the saved photo.
private struct BoothScene: View {
    let photo: UIImage?
    let background: UIImage?
    /// Your face, in the camera picture's pixels.
    let face: CGRect?
    let fishes: [Fish]
    let pose: BoothPose
    let previousPose: BoothPose
    let poseAge: Double
    let time: Double
    let size: CGSize
    let placed: [Fish.ID: CGPoint]
    let flips: [Fish.ID: Date]
    let now: Date
    let live: Bool
    var onDrag: (Fish.ID, CGPoint) -> Void
    var onTap: (Fish.ID) -> Void

    var body: some View {
        let faceRect = faceInView
        ZStack {
            // Your tank behind you (or just the tank, with no camera).
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
            } else if let background {
                Image(uiImage: background).resizable().scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
                Image(systemName: "person.fill")
                    .font(.system(size: size.height * 0.55))
                    .foregroundStyle(Theme.ink.opacity(0.35))
                    .offset(y: size.height * 0.12)
            } else {
                TankBackdrop(style: .decorated)
            }

            // Your goggles / your sparkle.
            if pose == .cool, let faceRect {
                Text("🕶️").font(.system(size: faceRect.width * 0.95))
                    .position(x: faceRect.midX, y: faceRect.minY + faceRect.height * 0.42)
                    .allowsHitTesting(false)
            }
            if pose == .heart, let faceRect {
                HeartShape()
                    .stroke(Theme.blush.opacity(0.85), style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [2, 14]))
                    .frame(width: heartSize(faceRect).width, height: heartSize(faceRect).height)
                    .position(x: faceRect.midX, y: faceRect.midY + faceRect.height * 0.05)
                    .scaleEffect(1 + 0.03 * sin(time * 4))
                    .allowsHitTesting(false)
            }

            if pose == .rainbow {
                let f = faceRect ?? fallbackFace
                ForEach(0..<6, id: \.self) { band in
                    let r = f.width * (1.1 + 0.12 * CGFloat(band))
                    Circle()
                        .trim(from: 0.5, to: 1)
                        .stroke([Color.red, .orange, .yellow, .green, .blue, .purple][band].opacity(0.75), lineWidth: f.width * 0.11)
                        .frame(width: r * 2, height: r * 2)
                        .position(x: f.midX, y: f.midY + f.height * 0.1)
                }
                .allowsHitTesting(false)
            }

            ForEach(Array(fishes.enumerated()), id: \.element.id) { i, fish in
                fishView(fish, index: i, face: faceRect)
            }

            if pose == .party {
                PartyConfetti(time: time, size: size)
                    .allowsHitTesting(false)
            }
            if pose == .hug, let faceRect {
                Text("💞").font(.system(size: faceRect.width * 0.35))
                    .position(x: faceRect.midX, y: faceRect.minY - faceRect.height * 0.15 + 6 * sin(time * 3))
                    .allowsHitTesting(false)
            }

            // A kiss lands: hearts pop.
            if pose == .kiss, let faceRect, poseAge > 1.6 {
                let cheek = CGPoint(x: faceRect.minX + faceRect.width * 0.12, y: faceRect.midY + faceRect.height * 0.12)
                ForEach(0..<4, id: \.self) { k in
                    let a = (poseAge - 1.6 - Double(k) * 0.25).truncatingRemainder(dividingBy: 1.6)
                    if a > 0 {
                        Text("💗").font(.system(size: 26 + 10 * a))
                            .position(x: cheek.x - 20 + CGFloat(k) * 14, y: cheek.y - CGFloat(a) * 90)
                            .opacity(1 - a / 1.6)
                    }
                }
            }

            if live && face == nil && photo != nil {
                Ellipse()
                    .strokeBorder(.white, style: StrokeStyle(lineWidth: 4, dash: [12, 10]))
                    .frame(width: size.width * 0.22, height: size.height * 0.48)
                    .overlay(alignment: .bottom) {
                        Text("Look at the camera").font(Theme.font(15, .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).background(Capsule().fill(Theme.ink.opacity(0.6))).offset(y: 26)
                    }
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .coordinateSpace(.named("booth"))
    }

    // MARK: Where your face is on screen

    /// The camera picture fills the frame (aspect fill), so the face moves
    /// with it. Without a face, a place in the middle.
    private var faceInView: CGRect? {
        let fallback = CGRect(x: size.width * 0.39, y: size.height * 0.2, width: size.width * 0.22, height: size.height * 0.42)
        guard let face, let photo else { return photo == nil ? fallback : nil }
        let image = photo.size
        let scale = max(size.width / image.width, size.height / image.height)
        let dx = (size.width - image.width * scale) / 2
        let dy = (size.height - image.height * scale) / 2
        return CGRect(x: face.minX * scale + dx, y: face.minY * scale + dy,
                      width: face.width * scale, height: face.height * scale)
    }

    private var fallbackFace: CGRect {
        CGRect(x: size.width * 0.39, y: size.height * 0.2, width: size.width * 0.22, height: size.height * 0.42)
    }

    private func heartSize(_ face: CGRect) -> CGSize {
        CGSize(width: min(face.width * 2.3, size.width * 0.6), height: min(face.height * 1.6, size.height * 0.8))
    }

    // MARK: Fish

    private func fishView(_ fish: Fish, index i: Int, face: CGRect?) -> some View {
        let width = min(size.width * 0.17, 200)
        let target = placed[fish.id] ?? blended(index: i, face: face)
        let flipAge = flips[fish.id].map { now.timeIntervalSince($0) } ?? 99
        let flip = flipAge < 0.8 ? (1 - pow(1 - flipAge / 0.8, 3)) * 360 : 0
        let facingLeft = target.x > size.width / 2
        return FishPortrait(fish: fish, width: width)
            .overlay(alignment: .topLeading) {
                if pose == .cool {
                    Text("🕶️").font(.system(size: width * 0.28))
                        .position(x: width * 0.78, y: width * 230 / 270 * 0.42)
                }
            }
            .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
            .rotationEffect(.degrees(flip + sin(time * 3 + Double(i)) * 5))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .named("booth"))
                    .onChanged { value in onDrag(fish.id, value.location) }
            )
            .onTapGesture { onTap(fish.id) }
            .position(target)
            .accessibilityLabel(fish.name)
    }

    /// Smoothly swimming from the last pose into this one.
    private func blended(index i: Int, face: CGRect?) -> CGPoint {
        let to = spot(for: pose, index: i, face: face)
        guard poseAge < 1.4 else { return to }
        let from = spot(for: previousPose, index: i, face: face)
        let p = poseAge / 1.4
        let e = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
        return CGPoint(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e)
    }

    private func spot(for pose: BoothPose, index i: Int, face: CGRect?) -> CGPoint {
        let n = max(1, fishes.count)
        let f = face ?? CGRect(x: size.width * 0.39, y: size.height * 0.2, width: size.width * 0.22, height: size.height * 0.42)
        let phase = Double(i) * 1.7
        switch pose {
        case .swim:
            // Lazy loops around the picture, keeping clear of your face.
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let x = size.width / 2 + side * size.width * (0.3 + 0.08 * CGFloat(sin(time * 0.5 + phase)))
            let y = size.height * (0.2 + 0.6 * CGFloat(i / 2) / CGFloat(max(1, (n + 1) / 2)))
                + 20 * CGFloat(sin(time * 0.9 + phase))
            return CGPoint(x: x, y: y)
        case .heart:
            // Spread round the heart outline around your face.
            let hs = heartSize(f)
            let t = (Double(i) + 0.5) / Double(n)
            let p = HeartShape.point(at: t, in: CGRect(x: f.midX - hs.width / 2, y: f.midY + f.height * 0.05 - hs.height / 2,
                                                       width: hs.width, height: hs.height))
            return CGPoint(x: p.x, y: p.y + 4 * CGFloat(sin(time * 3 + phase)))
        case .crown:
            // Round and round your head.
            let a = time * 1.2 + Double(i) / Double(n) * 2 * .pi
            return CGPoint(x: f.midX + cos(a) * f.width * 1.0,
                           y: f.minY - f.height * 0.05 + sin(a) * f.height * 0.18)
        case .kiss:
            if i == 0 {
                // The first fish swims up to your cheek.
                let wiggle = sin(time * 8) * 3
                return CGPoint(x: f.minX - f.width * 0.15 + wiggle, y: f.midY + f.height * 0.12)
            }
            let x = f.maxX + f.width * (0.5 + 0.35 * CGFloat(i % 2))
            return CGPoint(x: min(size.width - 60, x), y: f.minY + f.height * 0.35 * CGFloat(i))
        case .cool:
            // A cool row along the bottom.
            let x = size.width * (CGFloat(i) + 0.5) / CGFloat(n)
            return CGPoint(x: x, y: size.height * 0.84 + 6 * CGFloat(sin(time * 2 + phase)))
        case .party:
            // Dancing round you in a big bouncy circle.
            let a = time * 0.9 + Double(i) / Double(n) * 2 * .pi
            return CGPoint(x: f.midX + cos(a) * min(size.width * 0.38, f.width * 1.9),
                           y: f.midY + f.height * 0.3 + sin(a) * f.height * 0.75 - abs(sin(time * 6 + phase)) * 18)
        case .rainbow:
            // Riding along the rainbow over your head.
            let t = (Double(i) + 0.5) / Double(n)
            let a = Double.pi + t * Double.pi
            let r = f.width * 1.4
            return CGPoint(x: f.midX + cos(a) * r, y: f.midY + f.height * 0.1 + sin(a) * r + 4 * CGFloat(sin(time * 3 + phase)))
        case .peekaboo:
            // Peeking up from the bottom edge, one by one.
            let x = size.width * (CGFloat(i) + 0.5) / CGFloat(n)
            let peek = max(0, sin(time * 1.6 + phase))
            return CGPoint(x: x, y: size.height + 30 - CGFloat(peek) * size.height * 0.2)
        case .hug:
            // Snuggled on your shoulders and cheeks.
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let row = CGFloat(i / 2)
            return CGPoint(x: f.midX + side * f.width * (0.75 + 0.35 * row),
                           y: f.maxY + f.height * (0.05 + 0.3 * row) + 3 * CGFloat(sin(time * 2 + phase)))
        }
    }
}

/// Confetti falling for the party pose.
private struct PartyConfetti: View {
    let time: Double
    let size: CGSize

    var body: some View {
        Canvas { context, _ in
            let colors: [Color] = [Theme.sunshine, Theme.blush, Theme.mint, Theme.sky, Theme.coral, Theme.violet]
            for i in 0..<60 {
                let seed = Double(i) * 53.7
                let x = (seed * 7).truncatingRemainder(dividingBy: size.width) + 12 * sin(time * 2 + seed)
                let speed = 60 + seed.truncatingRemainder(dividingBy: 80)
                let y = (time * speed + seed * 11).truncatingRemainder(dividingBy: size.height + 40) - 20
                var piece = context
                piece.translateBy(x: x, y: y)
                piece.rotate(by: .radians(time * 3 + seed))
                piece.fill(Path(CGRect(x: -5, y: -3, width: 10, height: 6)), with: .color(colors[i % colors.count]))
            }
        }
    }
}

/// A whole heart (for fish to line up on).
nonisolated private struct HeartShape: Shape {
    /// A point on the heart, t from 0 to 1 all the way round.
    static func point(at t: Double, in rect: CGRect) -> CGPoint {
        let a = t * 2 * .pi
        let x = 16 * pow(sin(a), 3)
        let y = 13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)
        return CGPoint(x: rect.midX + CGFloat(x / 34) * rect.width,
                       y: rect.minY + CGFloat((13 - y) / 30) * rect.height)
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        for i in 0...80 {
            let pt = Self.point(at: Double(i) / 80, in: rect)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - The camera (with the "you in front of your tank" cut-out)

@Observable
final class BoothCamera {
    private(set) var frame: UIImage?
    private(set) var face: CGRect?
    private(set) var message: String?
    /// The child's tank, drawn as a picture, to put behind them.
    private(set) var background: UIImage?
    /// Showing a photo from the library instead of the live camera.
    private(set) var isPhoto = false
    /// This iPad has a front camera.
    private(set) var hasCamera = false

    @ObservationIgnored let engine = CameraEngine()
    @ObservationIgnored private var rotation: AVCaptureDevice.RotationCoordinator?
    @ObservationIgnored private var rotationWatch: NSKeyValueObservation?

    /// Draws the child's own tank (water, plants, decorations) once.
    func makeBackground(size: CGSize, game: GameState) {
        guard background == nil, size.width > 0 else { return }
        let content = ZStack {
            TankBackdrop(style: .decorated)
            DecorLayer(decor: game.data.decor, size: size)
            PlantsLayer(plants: game.data.plants.filter(\.isInTank), size: size, time: 0)
            TankArtLayer(art: game.data.art, size: size)
        }
        .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        guard let image = renderer.cgImage else { return }
        background = UIImage(cgImage: image)
        engine.setBackground(image)
    }

    func start() async {
        isPhoto = false
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            message = "The camera is off. A grown-up can turn it on in Settings."
            return
        }
        let ok = engine.configure(onFrame: { [weak self] image, face in
            Task { @MainActor in
                self?.frame = UIImage(cgImage: image)
                self?.face = face
            }
        })
        guard ok else {
            message = "No camera here: tap \"Use a photo\" to pick a picture of you!"
            return
        }
        hasCamera = true
        message = nil
        if let device = engine.device {
            let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
            rotation = coordinator
            engine.setCaptureAngle(coordinator.videoRotationAngleForHorizonLevelCapture)
            rotationWatch = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.new]) { [weak self] coordinator, _ in
                let angle = coordinator.videoRotationAngleForHorizonLevelCapture
                Task { @MainActor in self?.engine.setCaptureAngle(angle) }
            }
        }
        engine.run()
    }

    func stop() {
        engine.halt()
    }

    /// A photo instead of the camera: you're cut out of it and put in front
    /// of your tank, just like the live picture.
    func usePhoto(_ picked: UIImage) {
        engine.halt()
        isPhoto = true
        message = nil
        // Draw it upright first (photos can be stored sideways).
        let size = picked.size
        let upright = UIGraphicsImageRenderer(size: size).image { _ in picked.draw(in: CGRect(origin: .zero, size: size)) }
        guard let cgImage = upright.cgImage else { return }
        let engine = engine
        Task.detached { [weak self] in
            let result = engine.process(cgImage)
            await MainActor.run {
                self?.frame = UIImage(cgImage: result.image)
                self?.face = result.face
            }
        }
    }
}

/// Camera frames → you cut out (person segmentation) over your tank, plus
/// where your face is. Runs on a background queue.
nonisolated final class CameraEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private(set) var device: AVCaptureDevice?
    private let video = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "aquakind.camera")
    private let context = CIContext()
    private let lock = NSLock()
    private var background: CGImage?
    private var onFrame: (@Sendable (CGImage, CGRect?) -> Void)?
    private var frameCount = 0
    private let segmentation: VNGeneratePersonSegmentationRequest = {
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .balanced
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        return request
    }()
    private let faces = VNDetectFaceRectanglesRequest()

    func setBackground(_ image: CGImage) {
        lock.lock()
        background = image
        lock.unlock()
    }

    func configure(onFrame: @escaping @Sendable (CGImage, CGRect?) -> Void) -> Bool {
        self.onFrame = onFrame
        // Already set up (back from "Use a photo"): just run again.
        if device != nil { return true }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        self.device = device
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720
        guard session.canAddInput(input), session.canAddOutput(video) else {
            session.commitConfiguration()
            return false
        }
        session.addInput(input)
        session.addOutput(video)
        video.alwaysDiscardsLateVideoFrames = true
        video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        video.setSampleBufferDelegate(self, queue: queue)
        if let connection = video.connection(with: .video), connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
        session.commitConfiguration()
        return true
    }

    func run() { queue.async { self.session.startRunning() } }
    func halt() { queue.async { self.session.stopRunning() } }

    func setCaptureAngle(_ angle: CGFloat) {
        guard let connection = video.connection(with: .video), connection.isVideoRotationAngleSupported(angle) else { return }
        connection.videoRotationAngle = angle
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        frameCount += 1
        guard frameCount % 2 == 0, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up)
        guard let result = composite(CIImage(cvPixelBuffer: buffer), handler: handler) else { return }
        onFrame?(result.image, result.face)
    }

    /// A still photo through the same cut-out.
    func process(_ image: CGImage) -> (image: CGImage, face: CGRect?) {
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up)
        return composite(CIImage(cgImage: image), handler: handler) ?? (image, nil)
    }

    /// You, cut out and put in front of your tank, and where your face is.
    private func composite(_ camera: CIImage, handler: VNImageRequestHandler) -> (image: CGImage, face: CGRect?)? {
        let extent = camera.extent
        lock.lock()
        defer { lock.unlock() }
        try? handler.perform([segmentation, faces])

        var result = camera
        let background = self.background
        if let maskBuffer = segmentation.results?.first?.pixelBuffer, let background {
            // Scale the mask and the tank picture to the camera frame, then
            // keep you and swap everything else for your tank.
            var mask = CIImage(cvPixelBuffer: maskBuffer)
            mask = mask.transformed(by: CGAffineTransform(scaleX: extent.width / mask.extent.width,
                                                          y: extent.height / mask.extent.height))
            var tank = CIImage(cgImage: background)
            let scale = max(extent.width / tank.extent.width, extent.height / tank.extent.height)
            tank = tank.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            tank = tank.transformed(by: CGAffineTransform(translationX: (extent.width - tank.extent.width) / 2,
                                                          y: (extent.height - tank.extent.height) / 2))
            let blend = CIFilter.blendWithMask()
            blend.inputImage = camera
            blend.backgroundImage = tank
            blend.maskImage = mask
            if let output = blend.outputImage { result = output.cropped(to: extent) }
        }
        guard let image = context.createCGImage(result, from: extent) else { return nil }

        // The face, in the picture's pixels (top-left origin).
        var faceRect: CGRect?
        if let box = faces.results?.first?.boundingBox {
            faceRect = CGRect(x: box.minX * extent.width, y: (1 - box.maxY) * extent.height,
                              width: box.width * extent.width, height: box.height * extent.height)
        }
        return (image, faceRect)
    }
}

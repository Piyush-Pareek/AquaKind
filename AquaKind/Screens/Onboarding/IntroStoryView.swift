import AVFoundation
import AVKit
import Combine
import SwiftUI

/// Onboarding 2: the opening story, told by the sea guide and animated in
/// the logo's cartoon style (not a picture book):
/// hello → Bubbles and Mumma in the river → the storm → swept away →
/// alone in a puddle, colours washed out → the child drags a glass to scoop
/// him up → "let's build him a home".
/// Dev panel: which guide, which voice, animated or our own video.
/// Drawn in the prototype's 1194 × 834 space and scaled to fit any iPad.
struct IntroStoryView: View {
    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    @AppStorage(GuideSettings.story) private var storyRaw = IntroStoryMode.animated.rawValue

    enum Moment { case hello, river, storm, swept, puddle, rescue, rescued }

    struct Beat {
        let scene: Moment
        let line: GuideLine
        /// Shortest time on screen, so the animation can play out.
        var minimum: Double = 3
    }

    @State private var index = 0
    @State private var beatStart = Date.now
    @State private var talkingUntil = Date.now
    @State private var autoTask: Task<Void, Never>?
    @State private var glassDrag: CGSize = .zero
    @State private var scoopedAt: Date?
    @State private var playingVideo = false
    /// Thunder right after each lightning flash in the storm.
    @State private var thunderTask: Task<Void, Never>?

    private var guide: GuideKind { GuideKind(rawValue: guideRaw) ?? .turtle }
    private var voice: GuideVoiceMode { GuideVoiceMode(rawValue: voiceRaw) ?? .recorded }
    private static let rescueIndex = 5

    private var beats: [Beat] {
        let name = game.data.childName.isEmpty ? "friend" : game.data.childName
        return [
            Beat(scene: .hello, line: GuideLine(id: "hello", text: "Hi \(name)! \(guide.hello) Shall I tell you a story?")),
            Beat(scene: .river, line: GuideLine(id: "river", text: "Once upon a time, in a big blue river, lived a little fish called Bubbles… with his Mumma."), minimum: 4),
            Beat(scene: .storm, line: GuideLine(id: "storm", text: "One night, a huge storm came. Thunder! Lightning! Splash!"), minimum: 4.5),
            Beat(scene: .swept, line: GuideLine(id: "swept", text: "The rushing water swept little Bubbles far, far away from his Mumma!"), minimum: 4.5),
            Beat(scene: .puddle, line: GuideLine(id: "puddle", text: "In the morning he was all alone in a tiny puddle. The rain had washed all his colours away."), minimum: 4.5),
            Beat(scene: .rescue, line: GuideLine(id: "rescue", text: "Poor Bubbles! Can you help him? Drag the glass to the puddle and scoop him up!")),
            Beat(scene: .rescued, line: GuideLine(id: "rescued", text: "You saved him! Now let's build Bubbles a lovely new home.")),
        ]
    }

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.designScale
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let now = timeline.date
                let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
                let local = now.timeIntervalSince(beatStart)
                let beat = beats[min(index, beats.count - 1)]
                ZStack(alignment: .topLeading) {
                    IntroSceneArt(scene: beat.scene, time: t, local: reduceMotion ? 10 : local,
                                  scoop: scoopProgress(now))
                    if beat.scene == .rescue || beat.scene == .rescued {
                        rescueLayer(beat.scene, time: t, now: now)
                    }
                    GuideSpeaker(kind: guide, text: beat.line.text, time: t, talking: isTalking(now),
                                 size: 170, fontSize: 24)
                        .frame(width: 760, alignment: .leading)
                        .position(x: 410, y: 712)
                        .animation(.spring(duration: 0.35), value: index)
                    controls(beat, now: now)
                }
                .frame(width: Theme.designSize.width, height: Theme.designSize.height)
                .scaleEffect(s)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .background(Theme.ink)
        .ignoresSafeArea()
        .overlay {
            if playingVideo, let url = Self.videoURL {
                IntroVideo(url: url) { finishVideo() }
            }
        }
        .onAppear(perform: start)
        .onDisappear {
            autoTask?.cancel()
            thunderTask?.cancel()
            StormSounds.shared.stop()
            GuideVoice.shared.stop()
        }
        .onChange(of: index) { _, _ in playBeat() }
        .statusBarHidden()
    }

    // MARK: Flow

    private static var videoURL: URL? { Bundle.main.url(forResource: "IntroStory", withExtension: "mp4") }

    private func start() {
        if IntroStoryMode(rawValue: storyRaw) == .video, Self.videoURL != nil {
            playingVideo = true
        } else {
            playBeat()
        }
    }

    private func finishVideo() {
        playingVideo = false
        index = Self.rescueIndex   // onChange(of: index) plays it
    }

    private func playBeat() {
        autoTask?.cancel()
        let beat = beats[min(index, beats.count - 1)]
        beatStart = .now
        let duration = GuideVoice.shared.say(beat.line, guide: guide, mode: voice)
        talkingUntil = .now.addingTimeInterval(voice == .bubbles ? 1.2 : max(0.5, duration - 0.3))
        thunderTask?.cancel()
        switch beat.scene {
        case .storm:
            // Rain all through, and thunder just after each flash of lightning
            // (the flashes come every 2.3 s, see IntroSceneArt.storm).
            StormSounds.shared.startRain(volume: 0.55)
            SoundPlayer.shared.play(.whoosh, volume: 0.5)
            thunderTask = Task { @MainActor in
                var strike = 2.3
                while !Task.isCancelled {
                    let wait = strike + 0.15 - Date.now.timeIntervalSince(beatStart)
                    if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                    if Task.isCancelled { break }
                    StormSounds.shared.thunder(volume: 0.9)
                    strike += 2.3
                }
            }
        case .swept:
            // Still raining while the rushing water carries him away; one last rumble.
            StormSounds.shared.startRain(volume: 0.45)
            SoundPlayer.shared.play(.whoosh, volume: 0.7)
            thunderTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.6))
                if !Task.isCancelled { StormSounds.shared.thunder(volume: 0.6) }
            }
        case .rescued:
            StormSounds.shared.stop()
            SoundPlayer.shared.play(.yay, volume: 0.8)
        default:
            StormSounds.shared.stop()
        }
        // No moving on by itself: one clear rule for the child. The guide
        // speaks; when she has finished, Next appears (with a hand tapping it).
        _ = duration
    }

    /// Her mouth moves only while the voice is really playing.
    private func isTalking(_ now: Date) -> Bool {
        if voice == .bubbles { return now < talkingUntil }
        return now.timeIntervalSince(beatStart) < 0.4 || GuideVoice.shared.isSpeaking
    }

    /// Next shows once she's finished talking and the scene has played out.
    private func nextReady(_ now: Date) -> Bool {
        let beat = beats[min(index, beats.count - 1)]
        let local = now.timeIntervalSince(beatStart)
        return local >= min(beat.minimum, 3) && !isTalking(now)
    }

    private func next() {
        if index >= beats.count - 1 {
            GuideVoice.shared.stop()
            withAnimation(.easeInOut(duration: 0.4)) { game.finishStory() }
        } else {
            withAnimation(.easeInOut(duration: 0.4)) { index += 1 }
        }
    }

    private func back() {
        if index == 0 {
            GuideVoice.shared.stop()
            withAnimation(.easeInOut(duration: 0.4)) { game.backToName() }
        } else {
            scoopedAt = nil
            glassDrag = .zero
            withAnimation(.easeInOut(duration: 0.4)) { index -= 1 }
        }
    }

    // MARK: Buttons

    @ViewBuilder
    private func controls(_ beat: Beat, now: Date) -> some View {
        Button("Back", action: back)
            .buttonStyle(.chunkySecondary)
            .position(x: 90, y: 50)
        if index < Self.rescueIndex {
            Button("Skip story") {
                withAnimation(.easeInOut(duration: 0.4)) { index = Self.rescueIndex }
            }
            .buttonStyle(.chunkySecondary)
            .position(x: 1090, y: 50)
        }
        switch beat.scene {
        case .rescue:
            EmptyView()
        case .rescued:
            if nextReady(now) {
                Button("Build his home ▸", action: next)
                    .buttonStyle(.chunky)
                    .position(x: 1040, y: 760)
                    .transition(.scale.combined(with: .opacity))
                GestureHand(motion: .tap(CGPoint(x: 1040, y: 760)), time: now.timeIntervalSinceReferenceDate, size: 54)
            }
        default:
            if nextReady(now) {
                Button("Next ▸", action: next)
                    .buttonStyle(.chunky)
                    .position(x: 1090, y: 760)
                    .transition(.scale.combined(with: .opacity))
                GestureHand(motion: .tap(CGPoint(x: 1090, y: 760)), time: now.timeIntervalSinceReferenceDate, size: 54)
            }
        }
    }

    // MARK: The rescue: drag the glass to the puddle

    private static let puddle = CGPoint(x: 600, y: 470)
    private static let glassHome = CGPoint(x: 960, y: 330)
    private static let glassScoop = CGPoint(x: 600, y: 330)

    private func scoopProgress(_ now: Date) -> Double {
        guard let scoopedAt else { return index > Self.rescueIndex ? 1 : 0 }
        return min(1, now.timeIntervalSince(scoopedAt) / 0.9)
    }

    @ViewBuilder
    private func rescueLayer(_ scene: Moment, time t: Double, now: Date) -> some View {
        let scooped = scene == .rescued || scoopedAt != nil
        let glass = scooped ? Self.glassScoop
            : CGPoint(x: Self.glassHome.x + glassDrag.width, y: Self.glassHome.y + glassDrag.height)
        let p = scoopProgress(now)

        if scene == .rescue && !scooped {
            // A dashed hint from the glass to the puddle, gently pulsing.
            Path { path in
                path.move(to: CGPoint(x: Self.glassHome.x - 70, y: Self.glassHome.y + 40))
                path.addQuadCurve(to: CGPoint(x: Self.puddle.x + 140, y: Self.puddle.y - 40),
                                  control: CGPoint(x: 820, y: 260))
            }
            .stroke(.white.opacity(0.55 + 0.35 * sin(t * 4)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [4, 16]))
            Text("👆").font(.system(size: 64))
                .position(x: Double(Self.glassHome.x) + 30 + sin(t * 3) * 8, y: Double(Self.glassHome.y) + 120)
                .allowsHitTesting(false)
        }

        IntroGlass(water: 0.62, time: t)
            .frame(width: 170, height: 190)
            .scaleEffect(scene == .rescued ? 1.25 : 1)
            .position(glass)
            .gesture(DragGesture()
                .onChanged { glassDrag = $0.translation }
                .onEnded { _ in dropGlass() }, including: scooped ? .none : .all)
            .onTapGesture { if !scooped { scoop() } }   // also works for one tap / VoiceOver
            .accessibilityLabel("Glass")
            .accessibilityHint("Scoop Bubbles up from the puddle")

        // Bubbles jumping from the puddle into the glass.
        if scooped {
            let from = CGPoint(x: Self.puddle.x, y: Self.puddle.y + 10)
            let to = CGPoint(x: Self.glassScoop.x, y: Self.glassScoop.y + 30)
            let cp = CGFloat(p)
            let x = from.x + (to.x - from.x) * cp
            let y = from.y + (to.y - from.y) * cp - sin(cp * .pi) * 150
            BubblesFishView(paint: FishPaint(), mood: p < 1 ? .worried : .normal, scale: scene == .rescued ? 0.55 : 0.45, time: t)
                .rotationEffect(.degrees(p < 1 ? -360 * p : 0))
                .position(x: x, y: y)
        }

        if scene == .rescued {
            ForEach(0..<8, id: \.self) { k in
                let a = Double(k) / 8 * 2 * .pi + t * 0.6
                Text("✨").font(.system(size: 30))
                    .position(x: Double(Self.glassScoop.x) + cos(a) * 150, y: Double(Self.glassScoop.y) + sin(a) * 120)
            }
        }
    }

    private func dropGlass() {
        let at = CGPoint(x: Self.glassHome.x + glassDrag.width, y: Self.glassHome.y + glassDrag.height)
        if hypot(at.x - Self.puddle.x, at.y - Self.puddle.y) < 190 {
            scoop()
        } else {
            withAnimation(.spring(duration: 0.4)) { glassDrag = .zero }
        }
    }

    private func scoop() {
        guard scoopedAt == nil else { return }
        withAnimation(.spring(duration: 0.35)) { scoopedAt = .now }
        SoundPlayer.shared.play(.bubble)
        Task {
            try? await Task.sleep(for: .seconds(1.0))
            SoundPlayer.shared.play(.sparkle)
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.easeInOut(duration: 0.4)) { index = Self.rescueIndex + 1 }
        }
    }
}

// MARK: - The scenes

/// Everything behind the guide: the river, the storm, the rushing water and
/// the puddle, all moving.
private struct IntroSceneArt: View {
    let scene: IntroStoryView.Moment
    let time: Double
    /// Seconds since this scene started.
    let local: Double
    /// 0…1: Bubbles leaving the puddle for the glass.
    let scoop: Double

    private static let mumma = FishPaint(colors: [
        .body: 0xFF8FB8, .tail: 0x8E7CF0, .fins: 0x8E7CF0, .sideFin: 0x8E7CF0, .stripe: 0xFFE27A,
    ])

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch scene {
            case .hello: hello
            case .river: river
            case .storm: storm
            case .swept: swept
            case .puddle, .rescue, .rescued: puddle
            }
        }
        .frame(width: Theme.designSize.width, height: Theme.designSize.height, alignment: .topLeading)
        .clipped()
        .accessibilityHidden(true)
    }

    // A calm sea to meet the guide.
    private var hello: some View {
        ZStack(alignment: .topLeading) {
            TankBackdrop(style: .decorated, time: time)
            bubbles(count: 10, speed: 0.08)
        }
    }

    // Bubbles and his Mumma, happy in the river.
    private var river: some View {
        ZStack(alignment: .topLeading) {
            underwater(top: Theme.waterTop, bottom: Theme.waterDeep, rays: true)
            reeds(sway: 0.04)
            BubblesFishView(paint: Self.mumma, scale: 0.85, time: time)
                .position(x: 520 + sin(time * 0.5) * 30, y: 320 + sin(time * 1.3) * 8)
            BubblesFishView(paint: .classic, mood: .normal, scale: 0.5, time: time)
                .scaleEffect(x: cos(time * 0.9) > 0 ? 1 : -1, y: 1)
                .position(x: 560 + sin(time * 0.9) * 200, y: 430 + sin(time * 1.8) * 40)
            Text("💛").font(.system(size: 40))
                .opacity(0.5 + 0.5 * sin(time * 2))
                .position(x: 640, y: 230 + sin(time * 1.4) * 10)
            bubbles(count: 12, speed: 0.07)
        }
    }

    // Night storm: rain, waves, lightning; the fish shake.
    private var storm: some View {
        let flash = local.truncatingRemainder(dividingBy: 2.3)
        let lightning = local > 0.6 && flash < 0.18
        return ZStack(alignment: .topLeading) {
            Color(hex: 0x0D1730)
            surface(y: 150, height: 34, speed: 3.2, colour: Color(hex: 0x1D3A66))
            underwater(top: Color(hex: 0x1D3A66), bottom: Color(hex: 0x0B1426), rays: false)
                .mask(alignment: .topLeading) { Rectangle().padding(.top, 170) }
            rain(count: 60, speed: 900)
            if lightning { bolt(x: 300 + CGFloat(Int(local / 2.3) % 3) * 260) }
            BubblesFishView(paint: Self.mumma, mood: .worried, scale: 0.8, time: time * 2)
                .offset(x: sin(time * 23) * 4)
                .position(x: 470, y: 420)
            BubblesFishView(paint: .classic, mood: .worried, scale: 0.5, time: time * 2)
                .offset(x: sin(time * 27) * 5, y: cos(time * 21) * 4)
                .position(x: 700, y: 470)
            Color.white.opacity(lightning ? 0.55 : 0).allowsHitTesting(false)
        }
    }

    // The current sweeps Bubbles away, spinning; Mumma calls after him.
    private var swept: some View {
        let p = min(1, local / 3.8)
        return ZStack(alignment: .topLeading) {
            underwater(top: Color(hex: 0x24477A), bottom: Color(hex: 0x0F1E3A), rays: false)
            ForEach(0..<26, id: \.self) { k in
                let speed = 700 + Double(k % 5) * 160
                let x = (local * speed + Double(k) * 173).truncatingRemainder(dividingBy: 1500) - 150
                Capsule().fill(.white.opacity(0.25))
                    .frame(width: 90 + CGFloat(k % 4) * 40, height: 5)
                    .position(x: x, y: 90 + Double((k * 97) % 600))
            }
            // Mumma stays where she is, calling; it's little Bubbles who is
            // carried off, spinning and getting smaller in the distance.
            BubblesFishView(paint: Self.mumma, mood: .worried, scale: 0.6, time: time * 1.5)
                .offset(x: sin(time * 9) * 6)
                .position(x: 250, y: 330)
            callout("Bubbles!", at: CGPoint(x: 250, y: 230))
                .opacity(local > 0.8 ? 1 : 0)
            BubblesFishView(paint: .classic, mood: .worried, scale: 0.5 - 0.3 * p, time: time * 3)
                .rotationEffect(.degrees(local * 420))
                .position(x: 480 + 820 * p, y: 380 + sin(local * 4) * 70)
            callout("Mumma!", at: CGPoint(x: min(1050, 480 + 820 * p), y: 260))
                .opacity(local > 1.2 && p < 0.95 ? 1 : 0)
        }
    }

    // Morning: a tiny puddle on the grass; his colours fade away.
    private var puddle: some View {
        let fade = scene == .puddle ? min(1, max(0, (local - 1.2) / 2.5)) : 1
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(hex: 0xFFE9B8), Color(hex: 0xBFEFFF)], startPoint: .top, endPoint: .bottom)
            sun
            cloud(x: 300 + local * 20, y: 120)
            Path { p in
                p.move(to: CGPoint(x: 0, y: 420))
                p.addCurve(to: CGPoint(x: 1194, y: 400), control1: CGPoint(x: 400, y: 370), control2: CGPoint(x: 800, y: 450))
                p.addLine(to: CGPoint(x: 1194, y: 834))
                p.addLine(to: CGPoint(x: 0, y: 834))
                p.closeSubpath()
            }
            .fill(Color(hex: 0x8BD17C))
            ForEach(0..<18, id: \.self) { k in
                let x = Double((k * 71) % 1150) + 20
                let y = 440 + Double((k * 53) % 200)
                Path { p in
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x - 6, y: y - 18))
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x + 7, y: y - 16))
                }
                .stroke(Theme.leafDark, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            Ellipse().fill(Color(hex: 0xB98A5E))
                .overlay(Ellipse().stroke(Theme.ink, lineWidth: 4))
                .frame(width: 470, height: 150)
                .position(x: 600, y: 480)
            Ellipse().fill(Theme.waterMid.opacity(0.9))
                .overlay(Ellipse().stroke(Theme.ink, lineWidth: 3))
                .frame(width: 400, height: 112)
                .position(x: 600, y: 476)
            if scoop == 0 {
                ZStack {
                    BubblesFishView(paint: FishPaint(), mood: .sad, scale: 0.45, time: time * 0.6)
                    BubblesFishView(paint: .classic, mood: .sad, scale: 0.45, time: time * 0.6)
                        .opacity(1 - fade)
                }
                .scaleEffect(x: sin(time * 0.4) > 0 ? 1 : -1, y: 1)
                .position(x: 600 + sin(time * 0.4) * 90, y: 470)
                .mask(alignment: .topLeading) {
                    // Only the top of him shows above the shallow water's edge.
                    Rectangle().frame(width: 1194, height: 505)
                }
            }
        }
    }

    // MARK: Pieces

    private func underwater(top: Color, bottom: Color, rays: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
            if rays {
                ForEach(0..<5, id: \.self) { k in
                    let x = 150 + Double(k) * 230 + sin(time * 0.3 + Double(k)) * 30
                    Path { p in
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x + 60, y: 0))
                        p.addLine(to: CGPoint(x: x + 160, y: 834))
                        p.addLine(to: CGPoint(x: x + 40, y: 834))
                        p.closeSubpath()
                    }
                    .fill(.white.opacity(0.08))
                }
            }
            Path { p in
                p.move(to: CGPoint(x: 0, y: 640))
                p.addCurve(to: CGPoint(x: 1194, y: 650), control1: CGPoint(x: 400, y: 610), control2: CGPoint(x: 800, y: 680))
                p.addLine(to: CGPoint(x: 1194, y: 834))
                p.addLine(to: CGPoint(x: 0, y: 834))
                p.closeSubpath()
            }
            .fill(Theme.sand)
        }
    }

    private func reeds(sway: Double) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<9, id: \.self) { k in
                let x = k < 4 ? 40 + Double(k) * 55 : 900 + Double(k - 4) * 60
                let bend = sin(time * 1.1 + Double(k)) * 30
                Path { p in
                    p.move(to: CGPoint(x: x, y: 660))
                    p.addQuadCurve(to: CGPoint(x: x + bend, y: 420 + Double((k * 37) % 90)),
                                   control: CGPoint(x: x - bend * 0.5, y: 540))
                }
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .overlay {
                    Path { p in
                        p.move(to: CGPoint(x: x, y: 660))
                        p.addQuadCurve(to: CGPoint(x: x + bend, y: 420 + Double((k * 37) % 90)),
                                       control: CGPoint(x: x - bend * 0.5, y: 540))
                    }
                    .stroke(k.isMultiple(of: 2) ? Theme.leaf : Theme.leafDark, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                }
            }
        }
    }

    private func bubbles(count: Int, speed: Double) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<count, id: \.self) { k in
                let rise = (time * speed + Double(k) * 0.13).truncatingRemainder(dividingBy: 1)
                let r = 5 + Double((k * 7) % 12)
                Circle().stroke(.white.opacity(0.7), lineWidth: 2.5)
                    .frame(width: r * 2, height: r * 2)
                    .position(x: Double((k * 113) % 1150) + 20 + sin(time + Double(k)) * 10, y: 820 - rise * 840)
            }
        }
    }

    private func surface(y: Double, height: Double, speed: Double, colour: Color) -> some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: y))
            var x = 0.0
            while x <= 1194 {
                p.addLine(to: CGPoint(x: x, y: y + sin(x / 70 + time * speed) * height * 0.5
                                      + sin(x / 23 - time * speed * 1.7) * height * 0.15))
                x += 12
            }
            p.addLine(to: CGPoint(x: 1194, y: 834))
            p.addLine(to: CGPoint(x: 0, y: 834))
            p.closeSubpath()
        }
        .fill(colour)
    }

    private func rain(count: Int, speed: Double) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<count, id: \.self) { k in
                let fall = (local * speed + Double(k) * 61).truncatingRemainder(dividingBy: 300)
                let x = Double((k * 89) % 1250) - 30 + fall * 0.25
                Capsule().fill(Color(hex: 0x9FC6FF).opacity(0.7))
                    .frame(width: 3, height: 26)
                    .rotationEffect(.degrees(14))
                    .position(x: x, y: fall - 20)
            }
        }
    }

    private func bolt(x: CGFloat) -> some View {
        Path { p in
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x - 30, y: 60))
            p.addLine(to: CGPoint(x: x + 5, y: 64))
            p.addLine(to: CGPoint(x: x - 35, y: 140))
        }
        .stroke(Theme.lemon, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
        .shadow(color: .white, radius: 12)
    }

    private var sun: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { k in
                Capsule().fill(Theme.sunshine)
                    .frame(width: 8, height: 34)
                    .offset(y: -86)
                    .rotationEffect(.degrees(Double(k) * 36 + time * 8))
            }
            Circle().fill(Theme.sunshine).overlay(Circle().stroke(Theme.ink, lineWidth: 4)).frame(width: 110, height: 110)
        }
        .position(x: 1020, y: 130)
    }

    private func cloud(x: Double, y: Double) -> some View {
        ZStack {
            Circle().frame(width: 90, height: 90).offset(x: -50, y: 10)
            Circle().frame(width: 120, height: 120)
            Circle().frame(width: 80, height: 80).offset(x: 60, y: 14)
        }
        .foregroundStyle(Color(hex: 0xC8D3DE))
        .position(x: x, y: y)
    }

    private func callout(_ text: String, at point: CGPoint) -> some View {
        Text(text)
            .font(Theme.font(26))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Capsule().fill(.white))
            .overlay(Capsule().stroke(Theme.ink, lineWidth: 3))
            .position(point)
    }
}

/// A glass with some water in it (for scooping Bubbles up).
struct IntroGlass: View {
    var water: Double
    var time: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let level = h * CGFloat(1 - water)
            ZStack(alignment: .topLeading) {
                GlassShape().fill(.white.opacity(0.55))
                Path { p in
                    p.move(to: CGPoint(x: 0, y: level))
                    var x: CGFloat = 0
                    while x <= w {
                        p.addLine(to: CGPoint(x: x, y: level + CGFloat(sin(Double(x) / 18 + time * 3) * 3)))
                        x += 6
                    }
                    p.addLine(to: CGPoint(x: w, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h))
                    p.closeSubpath()
                }
                .fill(Theme.waterMid.opacity(0.75))
                .mask(GlassShape())
                GlassShape().stroke(Theme.ink, style: StrokeStyle(lineWidth: 5, lineJoin: .round))
                Capsule().fill(.white.opacity(0.7)).frame(width: 10, height: h * 0.5).offset(x: w * 0.2, y: h * 0.18)
            }
        }
    }
}

nonisolated private struct GlassShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - r.width * 0.12, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.12, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Plays the team's own story video (IntroStory.mp4) full screen, with Skip.
private struct IntroVideo: View {
    let url: URL
    var onEnd: () -> Void
    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let player {
                VideoPlayer(player: player).ignoresSafeArea()
            }
            Button("Skip story", action: onEnd)
                .buttonStyle(.chunkySecondary)
                .padding(24)
        }
        .onAppear {
            let p = AVPlayer(url: url)
            player = p
            p.play()
        }
        .onDisappear { player?.pause() }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { _ in onEnd() }
    }
}

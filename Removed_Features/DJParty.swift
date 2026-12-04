import AVFoundation
import SwiftUI

/// DJ Party: the child is the DJ. Start the beat, change the speed with the
/// tempo slider, and hit the pads: each pad makes the fish do a trick (roll,
/// spin, jump, flip, dance) on the dance floor, under disco lights. "DROP!"
/// makes everyone do a trick at once. Well-trained fish do tidy tricks;
/// new ones are wobbly. Hungry or sleepy fish don't dance (care comes first).
struct DJParty: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var beat = DJBeat()
    @State private var bpm: Double = 110
    @State private var moves: [Fish.ID: Move] = [:]
    @State private var strobeAt = Date.distantPast
    @State private var dropAt = Date.distantPast
    @State private var bubblesAt = Date.distantPast

    struct Move: Equatable {
        var trick: Trick
        var start: Date
    }

    private var fishes: [Fish] { Array(game.fishInTank.prefix(6)) }

    private var blocked: String? {
        if game.isNight() {
            return "Shh… the fish are asleep. DJ Party tomorrow! 🌙"
        }
        if game.foodLevel() < 0.3 { return "The fish are too hungry to dance. Feed them first! 🍽️" }
        return nil
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date
            let t = now.timeIntervalSinceReferenceDate
            let phase = beat.phase(at: now)
            ZStack {
                DiscoStage(t: t, phase: phase, playing: beat.playing,
                           strobe: now.timeIntervalSince(strobeAt) < 0.6, drop: now.timeIntervalSince(dropAt) < 1.5)
                VStack(spacing: 0) {
                    header
                    danceFloor(now: now, t: t, phase: phase)
                    deck(t: t)
                }
                if now.timeIntervalSince(bubblesAt) < 2 {
                    BubbleBurst(age: now.timeIntervalSince(bubblesAt)).allowsHitTesting(false)
                }
                if let blocked {
                    Color.black.opacity(0.6).ignoresSafeArea()
                    VStack(spacing: 16) {
                        Text(blocked).font(Theme.font(30)).foregroundStyle(.white).multilineTextAlignment(.center)
                        Button("Back to my tank") { dismiss() }.buttonStyle(.chunky)
                    }
                }
            }
        }
        .statusBarHidden()
        .onAppear { SoundPlayer.shared.pauseMusic() }
        .onDisappear {
            beat.stop()
            SoundPlayer.shared.resume()
        }
    }

    // MARK: Parts

    private var header: some View {
        HStack {
            Button { dismiss() } label: { Label("Back", systemImage: "chevron.left") }.buttonStyle(.chunkySecondary)
            Spacer()
            Text("🎧 DJ \(game.childName)'s Fish Party 🪩")
                .font(Theme.font(34)).foregroundStyle(.white)
                .shadow(color: Color(hex: 0xFF4FD8), radius: 12)
            Spacer()
            Color.clear.frame(width: 110, height: 10)
        }
        .padding(.horizontal, 30)
        .padding(.top, 24)
    }

    private func danceFloor(now: Date, t: Double, phase: Double) -> some View {
        HStack(spacing: 30) {
            ForEach(fishes) { fish in
                let move = moves[fish.id]
                let k = move.map { now.timeIntervalSince($0.start) / 1.1 } ?? 2
                let bounce = beat.playing ? -abs(sin(phase * .pi)) * 22 : CGFloat(sin(t * 2)) * 6
                let skill = Double(move.flatMap { fish.skill($0.trick) } ?? 100)
                let wobble = k < 1 ? sin(t * 22) * (100 - skill) / 100 * 14 : 0
                FishPortrait(fish: fish, width: 170)
                    .modifier(TrickMotion(trick: move?.trick, k: min(1, max(0, k)), wobble: wobble))
                    .offset(y: bounce)
                    .overlay(alignment: .bottom) {
                        Text(fish.name).font(Theme.font(16, .bold)).foregroundStyle(.white).offset(y: 40)
                    }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func deck(t: Double) -> some View {
        HStack(alignment: .center, spacing: 26) {
            Turntable(t: t, spinning: beat.playing) { scratch(.spin) }
            VStack(spacing: 14) {
                // The music: one big, clear button (it used to be a small
                // "Beat" pad among the trick pads, and children couldn't find it).
                GlossyPillButton(title: beat.playing ? "Stop music" : "Start music",
                                 symbol: beat.playing ? "stop.fill" : "play.fill",
                                 tint: beat.playing ? Color(hex: 0xF0506E) : Color(hex: 0x4CC15A), height: 64) {
                    beat.playing ? beat.stop() : beat.start(bpm: bpm)
                    if beat.playing { game.completeQuest(.djBeat) }
                }
                .accessibilityLabel(beat.playing ? "Stop the music" : "Start the music")
                HStack(spacing: 12) {
                    ForEach(Trick.allCases) { trick in
                        Pad(title: trick.title, systemImage: trick.systemImage, color: padColor(trick)) { perform(trick) }
                    }
                }
                HStack(spacing: 12) {
                    Pad(title: "Bubbles", systemImage: "circle.grid.3x3.fill", color: Theme.sky) {
                        bubblesAt = .now
                        SoundPlayer.shared.play(.bubble)
                    }
                    Pad(title: "Lights", systemImage: "light.max", color: Theme.violet) {
                        strobeAt = .now
                        SoundPlayer.shared.play(.sparkle, volume: 0.6)
                    }
                    Pad(title: "DROP!", systemImage: "bolt.fill", color: Theme.blush) { drop() }
                }
                HStack(spacing: 12) {
                    Image(systemName: "tortoise.fill").foregroundStyle(.white)
                    Slider(value: $bpm, in: 80...140, step: 5) { editing in
                        if !editing && beat.playing { beat.start(bpm: bpm) }
                    }
                    .tint(Theme.sunshine)
                    .frame(width: 380)
                    Image(systemName: "hare.fill").foregroundStyle(.white)
                    Text("\(Int(bpm)) BPM").font(Theme.font(18, .bold)).foregroundStyle(.white).frame(width: 100)
                }
            }
            Turntable(t: t + 1, spinning: beat.playing) { scratch(.dance) }
        }
        .padding(22)
        .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x1B1530).opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(Color(hex: 0xFF4FD8).opacity(0.7), lineWidth: 3))
        .padding(.horizontal, 30)
        .padding(.bottom, 26)
    }

    private func padColor(_ trick: Trick) -> Color {
        switch trick {
        case .roll: Theme.coral
        case .spin: Theme.sunshine
        case .jump: Theme.mint
        case .flip: Theme.pink
        case .dance: Theme.tangerine
        }
    }

    // MARK: Actions

    private func perform(_ trick: Trick, delayStep: Double = 0.12) {
        for (i, fish) in fishes.enumerated() {
            Task {
                try? await Task.sleep(for: .seconds(Double(i) * delayStep))
                moves[fish.id] = Move(trick: trick, start: .now)
            }
        }
        SoundPlayer.shared.play(.whoosh, volume: 0.6)
    }

    @State private var lastScratch = Date.distantPast

    /// A disc spun by hand: a scratch, and the fish answer with a move
    /// (left disc: spin, right disc: dance). Not too often, so it stays a beat.
    private func scratch(_ trick: Trick) {
        guard Date.now.timeIntervalSince(lastScratch) > 0.6 else { return }
        lastScratch = .now
        SoundPlayer.shared.play(.whoosh, volume: 0.6)
        perform(trick, delayStep: 0.08)
    }

    private func drop() {
        dropAt = .now
        strobeAt = .now
        SoundPlayer.shared.play(.yay)
        for (i, fish) in fishes.enumerated() {
            moves[fish.id] = Move(trick: Trick.allCases[i % Trick.allCases.count], start: .now)
        }
    }
}

/// How a trick looks on the dance floor (k: 0 → 1 over the trick).
private struct TrickMotion: ViewModifier {
    var trick: Trick?
    var k: Double
    var wobble: Double

    func body(content: Content) -> some View {
        let e = 1 - pow(1 - k, 3)
        switch trick {
        case .roll?:
            content.rotationEffect(.degrees(360 * e + wobble))
        case .spin?:
            content.scaleEffect(x: cos(e * 2 * .pi), y: 1).rotationEffect(.degrees(wobble))
        case .jump?:
            content.offset(y: -170 * sin(k * .pi)).rotationEffect(.degrees(wobble))
        case .flip?:
            content.rotation3DEffect(.degrees(360 * e), axis: (x: 1, y: 0, z: 0)).offset(y: -90 * sin(k * .pi))
        case .dance?:
            content.rotationEffect(.degrees(sin(k * 4 * .pi) * 22 + wobble)).offset(x: sin(k * 6 * .pi) * 30 * (1 - k))
        case nil:
            content
        }
    }
}

/// A big glowing pad.
private struct Pad: View {
    let title: String
    let systemImage: String
    let color: Color
    var action: () -> Void
    @State private var hit = Date.distantPast

    var body: some View {
        Button {
            hit = .now
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: systemImage).font(.system(size: 28, weight: .bold))
                Text(title).font(Theme.font(17))
            }
            .foregroundStyle(Theme.ink)
            .frame(width: 104, height: 84)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.85), lineWidth: 3))
            .shadow(color: color.opacity(0.9), radius: 14)
        }
        .buttonStyle(PadPress())
        .sensoryFeedback(.impact(weight: .medium), trigger: hit)
    }
}

private struct PadPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.9 : 1).brightness(configuration.isPressed ? 0.15 : 0)
    }
}

/// A record deck. Put a finger on the disc and turn it round: it follows
/// your finger, like a DJ scratching, and `onScratch` fires every bit of a turn.
private struct Turntable: View {
    var t: Double
    var spinning: Bool
    var onScratch: () -> Void = {}
    /// How far the child has turned it by hand (degrees).
    @State private var handTurn: Double = 0
    @State private var lastAngle: Double?
    @State private var sinceScratch: Double = 0

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: 0x111111)).frame(width: 150, height: 150)
            ForEach(0..<5, id: \.self) { i in
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 2).frame(width: CGFloat(140 - i * 22))
            }
            Circle().fill(Theme.coral).frame(width: 46, height: 46)
                .overlay(Text("🐟").font(.system(size: 22)))
            Rectangle().fill(.white.opacity(0.5)).frame(width: 3, height: 60).offset(y: -40)
        }
        .rotationEffect(.degrees((spinning ? t * 200 : 0) + handTurn))
        .overlay(Circle().strokeBorder(Color(hex: 0xFF4FD8).opacity(0.6), lineWidth: 3))
        .overlay(alignment: .bottom) {
            Text("Spin me!")
                .font(Theme.font(14, .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule().fill(Color(hex: 0xFF4FD8).opacity(0.85)))
                .offset(y: 16)
                .allowsHitTesting(false)
        }
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    // The finger's angle round the middle of the disc.
                    let angle = atan2(v.location.y - 75, v.location.x - 75) * 180 / .pi
                    if let last = lastAngle {
                        var d = angle - last
                        if d > 180 { d -= 360 }
                        if d < -180 { d += 360 }
                        handTurn += d
                        sinceScratch += abs(d)
                        if sinceScratch > 50 {
                            sinceScratch = 0
                            onScratch()
                        }
                    }
                    lastAngle = angle
                }
                .onEnded { _ in
                    lastAngle = nil
                    sinceScratch = 0
                }
        )
        .accessibilityLabel("Record. Turn it with your finger to scratch")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onScratch() }
    }
}

/// Dark stage, a spinning disco ball, sweeping lights and a glowing floor.
private struct DiscoStage: View {
    var t: Double
    var phase: Double
    var playing: Bool
    var strobe: Bool
    var drop: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0x120A2A), Color(hex: 0x2A0E4A), Color(hex: 0x0A0618)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            let colors: [Color] = [Color(hex: 0xFF4FD8), Color(hex: 0x4FD8FF), Color(hex: 0xFFE14F), Color(hex: 0x7CFF4F), Color(hex: 0xFF7A4F)]
            let pulse = playing ? 0.5 + 0.5 * cos(phase * 2 * .pi) : 0.4
            // Sweeping beams from the ball
            let ball = CGPoint(x: w / 2, y: 70)
            for i in 0..<10 {
                let a = t * 0.8 * (i % 2 == 0 ? 1 : -1) + Double(i) * 0.63
                let end = CGPoint(x: ball.x + CGFloat(cos(a)) * w, y: ball.y + abs(CGFloat(sin(a))) * h * 1.2 + 200)
                let side = CGPoint(x: -(end.y - ball.y), y: end.x - ball.x)
                let len = max(1, hypot(side.x, side.y))
                let spread: CGFloat = 70
                var beam = Path()
                beam.move(to: ball)
                beam.addLine(to: CGPoint(x: end.x + side.x / len * spread, y: end.y + side.y / len * spread))
                beam.addLine(to: CGPoint(x: end.x - side.x / len * spread, y: end.y - side.y / len * spread))
                beam.closeSubpath()
                ctx.fill(beam, with: .color(colors[i % colors.count].opacity(0.10 + 0.12 * pulse)))
            }
            // The dance floor
            let tiles = 12, rows = 3
            let floorTop = h * 0.56
            for r in 0..<rows {
                for c in 0..<tiles {
                    let lit = (c + r + Int(phase)) % 3 == 0
                    let rect = CGRect(x: CGFloat(c) * w / CGFloat(tiles), y: floorTop + CGFloat(r) * 40, width: w / CGFloat(tiles) - 4, height: 36)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 6),
                             with: .color(colors[(c + r) % colors.count].opacity(lit && playing ? 0.55 : 0.15)))
                }
            }
            ctx.draw(Text("🪩").font(.system(size: 90)), at: ball)
            if strobe { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.25))) }
            if drop {
                for i in 0..<60 {
                    let x = CGFloat((i * 137) % Int(max(1, w)))
                    let y = CGFloat((Double(i * 53).truncatingRemainder(dividingBy: Double(h))) + t * 300).truncatingRemainder(dividingBy: h)
                    ctx.fill(Path(CGRect(x: x, y: y, width: 12, height: 7)), with: .color(colors[i % colors.count]))
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct BubbleBurst: View {
    var age: Double

    var body: some View {
        Canvas { ctx, size in
            for i in 0..<40 {
                let x = CGFloat((i * 97) % Int(max(1, size.width)))
                let y = size.height - CGFloat(age) * (300 + CGFloat(i % 7) * 60)
                let r = 8 + CGFloat(i % 5) * 4
                ctx.stroke(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(1 - age / 2)), lineWidth: 2)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - The beat

/// A simple drum loop (kick, snare, hi-hat) made in code and looped, so the
/// beat needs no extra sound files. Changing the tempo rebuilds the loop.
@Observable
final class DJBeat {
    private(set) var playing = false
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let player = AVAudioPlayerNode()
    @ObservationIgnored private var started = Date.now
    @ObservationIgnored private var bpm: Double = 110
    @ObservationIgnored private var attached = false

    /// Beats since the loop started (fractional).
    func phase(at date: Date) -> Double {
        guard playing else { return 0 }
        return date.timeIntervalSince(started) * bpm / 60
    }

    func start(bpm: Double) {
        guard SoundPlayer.shared.soundsOn else { return }
        self.bpm = bpm
        let rate = 44100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
        if !attached {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            attached = true
        }
        player.stop()
        guard let buffer = Self.loop(bpm: bpm, rate: rate, format: format) else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
        } catch {
            return
        }
        player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
        player.volume = 0.8
        player.play()
        started = .now
        playing = true
    }

    func stop() {
        player.stop()
        engine.pause()
        playing = false
        SoundPlayer.shared.activate()
    }

    /// One bar (4 beats): kick on every beat, snare on 2 and 4, hi-hats in between.
    private static func loop(bpm: Double, rate: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let beat = 60 / bpm
        let frames = AVAudioFrameCount(beat * 4 * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        let n = Int(frames)
        for i in 0..<n { data[i] = 0 }
        var seed: UInt32 = 1
        func noise() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / Float(1 << 24) * 2 - 1
        }
        func add(at seconds: Double, length: Double, _ sample: (Double) -> Float) {
            let start = Int(seconds * rate)
            let count = Int(length * rate)
            for j in 0..<count where start + j < n {
                data[start + j] += sample(Double(j) / rate)
            }
        }
        for b in 0..<4 {
            let at = Double(b) * beat
            // Kick: a falling low tone
            add(at: at, length: 0.28) { s in
                let f = 50 + 90 * exp(-s * 30)
                return Float(sin(2 * .pi * f * s) * exp(-s * 9)) * 0.9
            }
            if b == 1 || b == 3 {
                // Snare: noise + a little tone
                add(at: at, length: 0.2) { s in
                    (noise() * 0.5 + Float(sin(2 * .pi * 190 * s)) * 0.3) * Float(exp(-s * 18))
                }
            }
            // Hi-hats on the off-beats
            add(at: at + beat / 2, length: 0.05) { s in noise() * 0.25 * Float(exp(-s * 70)) }
        }
        // Keep it from clipping
        for i in 0..<n { data[i] = max(-1, min(1, data[i])) }
        return buffer
    }
}

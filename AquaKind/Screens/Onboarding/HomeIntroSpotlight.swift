import SwiftUI

/// Marks views the guide can point at (their bounds, by name).
nonisolated struct GuideTargetKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Lets the guide point at this view (see `GuideTargetKey`).
    func guideTarget(_ name: String) -> some View {
        anchorPreference(key: GuideTargetKey.self, value: .bounds) { [name: $0] }
    }
}

/// The first look at the new tank: the lights go down, a stage spotlight
/// shines on white Bubbles swimming, the guide carries on the story
/// ("he's still all white… let's give him his colours back!") and a finger
/// points at Aqua Art. Tapping it opens Aqua Art.
struct HomeIntroSpotlight: View {
    /// Where the Aqua Art button is (screen points), if known.
    var target: CGRect?
    /// Where the real Bubbles is swimming right now (screen points), read
    /// every frame so the light follows him.
    var fish: () -> CGPoint? = { nil }
    /// What the guide says (the last line points at the target).
    var lines: [GuideLine] = HomeIntroSpotlight.colourLines
    /// What Bubbles says in his bubble.
    var fishSays = "Can you give me my colours back?"
    /// Spoken name of the button the finger points at.
    var targetName = "Aqua Art"
    /// How many lines are said with the lights still on (then it dims).
    var calmLines = 2
    var onGo: () -> Void

    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var start = Date.now
    @State private var lineIndex = 0
    @State private var talkingUntil = Date.now
    @State private var pointing = false
    /// When the lights started going down (nil = still on).
    @State private var darkStart: Date?
    /// The guide's lines, one after another. Stopped when this goes away, so
    /// the voice never carries on with no guide on screen.
    @State private var speakTask: Task<Void, Never>?

    private var guide: GuideKind { GuideKind(rawValue: guideRaw) ?? .turtle }

    /// The first lines are said with the lights on, so the child can enjoy
    /// the tank they just built before anything else happens.
    static let colourLines = [
        GuideLine(id: "home_welcome", text: "Ta-da! This is Bubbles' new home, and YOU built it! Look at him swimming around."),
        GuideLine(id: "home_welcome2", text: "Your sand, your rock… Bubbles loves it here. Have a good look!"),
        GuideLine(id: "home_dark", text: "Hmm… but look closely at Bubbles. He's still all white."),
        GuideLine(id: "home_colour", text: "Let's give him his colours back! Tap Aqua Art."),
    ]

    /// After colouring: first enjoy happy, colourful Bubbles (lights on),
    /// then the story leads to his first meal.
    static let hungryLines = [
        GuideLine(id: "home_happy", text: "Wow, look at Bubbles! His colours are back and he's SO happy. Watch him swim!"),
        GuideLine(id: "home_mumma_food", text: "Back in the river, his Mumma always gave him a snack after a big day…"),
        GuideLine(id: "home_food", text: "…and after all that, his tummy is rumbling! Let's give him his first meal. Tap Aqua Care, then Food!"),
    ]

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSince(start)
                let size = geo.size
                let s = size.designScale
                let stage = fish() ?? CGPoint(x: size.width * 0.44, y: size.height * 0.5)
                // The lights dim over the first second.
                let dim = darkStart.map { min(1, timeline.date.timeIntervalSince($0) / 1.6) } ?? 0

                ZStack(alignment: .topLeading) {
                    darkness(size: size, stage: stage, scale: s, dim: dim, t: t)
                        .allowsHitTesting(true)
                        .contentShape(Rectangle())
                        .onTapGesture { }   // the tank waits until Aqua Art is tapped

                    // Bubbles asks for his colours (above the dark, next to him).
                    SpeechBubble(text: fishSays, fontSize: 20 * s)
                        .frame(maxWidth: 300 * s)
                        .fixedSize(horizontal: false, vertical: true)
                        .position(x: min(size.width - 180 * s, max(180 * s, stage.x + 150 * s)), y: max(80 * s, stage.y - 130 * s))
                        .opacity(dim)
                        .allowsHitTesting(false)

                    GuideSpeaker(kind: guide, text: lines[lineIndex].text, time: t,
                                 talking: timeline.date < talkingUntil, size: 160 * s, fontSize: 22 * s)
                        .frame(width: 700 * s, alignment: .leading)
                        .position(x: 30 * s + 350 * s, y: size.height - 110 * s)
                        .opacity(min(1, max(0, (t - 1.2) / 0.6)))
                        .animation(.spring(duration: 0.35), value: lineIndex)
                        .allowsHitTesting(false)

                    if pointing, let target {
                        // A glowing ring round Aqua Art and a finger pointing at it.
                        Circle()
                            .stroke(Theme.sunshine, lineWidth: 6)
                            .frame(width: max(target.width, target.height) + 24 + CGFloat(sin(t * 4)) * 6,
                                   height: max(target.width, target.height) + 24 + CGFloat(sin(t * 4)) * 6)
                            .position(x: target.midX, y: target.midY)
                            .allowsHitTesting(false)
                        PointingHand(direction: .right, size: 60 * s, time: t)
                            .position(x: target.minX - 56 * s, y: target.midY)
                        Button(action: onGo) {
                            Color.clear.frame(width: target.width + 24, height: target.height + 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .position(x: target.midX, y: target.midY)
                        .accessibilityLabel(targetName)
                    } else if pointing {
                        // No button position known: a big button instead.
                        Button(targetName, action: onGo)
                            .buttonStyle(.chunky)
                            .position(x: size.width - 140 * s, y: size.height * 0.5)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .onAppear(perform: speakFirst)
        .onDisappear {
            speakTask?.cancel()
            GuideVoice.shared.stop()
        }
    }

    // MARK: Story

    private func speakFirst() {
        start = .now
        let mode = GuideVoiceMode(rawValue: voiceRaw) ?? .recorded
        speakTask?.cancel()
        speakTask = Task {
            // A moment of just looking first: no talking, lights on.
            try? await Task.sleep(for: .seconds(1.5))
            for i in lines.indices {
                if Task.isCancelled { return }
                if i == min(calmLines, lines.count - 1) { darkStart = .now }   // now the lights go down
                withAnimation(.spring(duration: 0.35)) { lineIndex = i }
                let d = GuideVoice.shared.say(lines[i], guide: guide, mode: mode)
                talkingUntil = .now.addingTimeInterval(mode == .bubbles ? 1.2 : max(0.5, d - 0.3))
                if i == lines.count - 1 {
                    withAnimation(.easeOut(duration: 0.4)) { pointing = true }
                } else {
                    // Lines with the lights on stay a little longer, to enjoy the tank.
                    try? await Task.sleep(for: .seconds(max(d, i < calmLines ? 3.5 : 2) + 0.8))
                }
            }
        }
    }

    // MARK: Lights down, one soft pool of light that follows Bubbles

    /// No lamp and no beam: just the dark tank, and a soft round glow around
    /// Bubbles that goes gently from dark, to dim, to a soft white in the
    /// middle, with slow watery ripples in it (light through water).
    private func darkness(size: CGSize, stage: CGPoint, scale s: CGFloat, dim: Double, t: Double) -> some View {
        Canvas { context, canvasSize in
            let full = CGRect(origin: .zero, size: canvasSize)
            context.fill(Path(full), with: .color(.black.opacity(0.86 * dim)))

            // A pool that breathes a little, so it feels alive.
            let radius = (250 + 10 * CGFloat(sin(t * 1.3))) * s
            let pool = CGRect(x: stage.x - radius, y: stage.y - radius, width: radius * 2, height: radius * 2)

            // Cut the dark away softly: dark → dim → clear in the middle.
            context.blendMode = .destinationOut
            context.fill(Path(ellipseIn: pool), with: .radialGradient(
                Gradient(stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black.opacity(0.92), location: 0.35),
                    .init(color: .black.opacity(0.6), location: 0.6),
                    .init(color: .black.opacity(0.25), location: 0.82),
                    .init(color: .clear, location: 1),
                ]),
                center: stage, startRadius: 0, endRadius: radius))
            if pointing, let target {
                let hole = target.insetBy(dx: -14, dy: -14)
                context.fill(Path(roundedRect: hole, cornerRadius: hole.width / 2), with: .color(.black))
            }

            // A soft white glow in the middle (not too bright).
            context.blendMode = .normal
            context.fill(Path(ellipseIn: pool.insetBy(dx: radius * 0.25, dy: radius * 0.25)), with: .radialGradient(
                Gradient(colors: [.white.opacity(0.1 * dim), .white.opacity(0.04 * dim), .clear]),
                center: stage, startRadius: 0, endRadius: radius * 0.75))

            // Texture: slow, wobbly ripples of light, like sunlight through water.
            var water = context
            water.clip(to: Path(ellipseIn: pool.insetBy(dx: radius * 0.12, dy: radius * 0.12)))
            for k in 0..<5 {
                let r = radius * (0.2 + CGFloat(k) * 0.14) + CGFloat(sin(t * 0.9 + Double(k))) * 8 * s
                var ring = Path()
                let steps = 48
                for i in 0...steps {
                    let a = Double(i) / Double(steps) * 2 * .pi
                    let wobble = 1 + 0.06 * CGFloat(sin(a * 5 + t * 1.4 + Double(k) * 1.3))
                    let p = CGPoint(x: stage.x + CGFloat(cos(a)) * r * wobble, y: stage.y + CGFloat(sin(a)) * r * wobble * 0.9)
                    if i == 0 { ring.move(to: p) } else { ring.addLine(to: p) }
                }
                water.stroke(ring, with: .color(.white.opacity(0.04 * dim)), lineWidth: 5 * s)
            }
            for k in 0..<14 {
                let a = Double(k) * 2.4 + t * 0.25
                let d = radius * (0.2 + CGFloat((k * 37) % 60) / 100)
                let c = CGPoint(x: stage.x + CGFloat(cos(a)) * d, y: stage.y + CGFloat(sin(a)) * d * 0.9)
                let blob = (10 + CGFloat(k % 4) * 6) * s * (1 + 0.25 * CGFloat(sin(t * 2 + Double(k))))
                water.fill(Path(ellipseIn: CGRect(x: c.x - blob, y: c.y - blob * 0.7, width: blob * 2, height: blob * 1.4)),
                           with: .color(.white.opacity(0.035 * dim)))
            }
        }
    }
}

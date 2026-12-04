import AVFoundation
import SwiftUI

/// ▶ Play: a theme's short story, about a minute. 5 scenes, each with moving
/// pictures, a large caption and a calm narrator voice (the iPad's own voice,
/// offline). No fish host: the theme itself is the star.
/// Tap anywhere to go on. ✕ shows once the story has been played before;
/// the first time there's Skip.
///
/// Christmas is drawn scene by scene (ChristmasStoryScenes.swift), and its
/// scene 3 waits for the child's finger: "Tap the star!". Other themes show
/// big emoji pictures until they're drawn too.
struct ThemeStoryView: View {
    let theme: ThemeDay
    /// The last button: "Done", or "Build" when Build started the story.
    var doneTitle = "Done"
    var doneSymbol = "checkmark"
    var onDone: () -> Void

    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var sceneStart = Date.now
    @State private var narrator = ThemeNarrator()
    @State private var seenBefore = false
    /// The touch scene: has the child done it yet, and when.
    @State private var touched = false
    @State private var touchedAt = Date.distantFuture

    private var scene: ThemeDay.Scene { theme.story[min(index, theme.story.count - 1)] }
    private var isLast: Bool { index >= theme.story.count - 1 }
    /// Themes whose story is drawn scene by scene.
    private var drawn: Bool { theme.id == "christmas" }
    /// The scene that waits for the child's finger.
    private var touchScene: Int? { drawn ? 2 : nil }
    private var waitingForTouch: Bool { index == touchScene && !touched }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: theme.water), Color(hex: theme.water).mix(with: .black, by: 0.35)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            if drawn {
                drawnScene
            } else {
                DriftingMotifs(motifs: theme.motifs, count: 16, opacity: 0.22, size: 46)
                    .ignoresSafeArea()
                emojiScene
            }

            // The dots: where you are in the story.
            HStack(spacing: 10) {
                ForEach(theme.story.indices, id: \.self) { i in
                    Capsule()
                        .fill(.white.opacity(i <= index ? 0.95 : 0.35))
                        .frame(width: i == index ? 34 : 12, height: 12)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, isLast ? 130 : 40)
            .animation(.spring(duration: 0.3), value: index)
            .allowsHitTesting(false)

            if isLast {
                HStack(spacing: 24) {
                    GlossyPillButton(title: "Again", symbol: "arrow.counterclockwise", tint: Color(hex: 0x5B8DEF), height: 64) {
                        go(to: 0)
                    }
                    GlossyPillButton(title: doneTitle, symbol: doneSymbol, height: 64) { finish() }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 36)
                .transition(.scale.combined(with: .opacity))
            }

            if seenBefore {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 52, label: "Close the story") { finish() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(28)
            } else if !isLast {
                // The first watch can be skipped too: the story is offered, never forced.
                GlossyPillButton(title: "Skip", symbol: "forward.fill", tint: Color(hex: 0x8A97A8), height: 50) { finish() }
                    .fixedSize()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(28)
            }
        }
        .contentShape(Rectangle())
        // Tap to go on (except while the story waits for the star to be tapped).
        .onTapGesture { if !isLast && !waitingForTouch { go(to: index + 1) } }
        .statusBarHidden()
        .accessibilityAction(named: "Next") { if !isLast { next() } }
        .onAppear { seenBefore = game.data.themeStoriesPlayed.contains(theme.id) }
        // Each scene: say it, wait for it to be read, then go on by itself.
        .task(id: index) {
            sceneStart = .now
            narrator.say(scene.text)
            if isLast {
                game.markThemeStoryPlayed(theme.id)
                return
            }
            if index == touchScene {
                await waitForTouch()
                return
            }
            try? await Task.sleep(for: .seconds(Self.duration(of: scene.text)))
            if !Task.isCancelled { go(to: index + 1) }
        }
        .onDisappear { narrator.stop() }
    }

    // MARK: Scenes

    /// A drawn, animated scene filling the screen, with the caption on a soft band.
    private var drawnScene: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            // With Reduce Motion everything shows straight away, standing still.
            let age = reduceMotion ? 10 : timeline.date.timeIntervalSince(sceneStart)
            let litAge = reduceMotion && touched ? 10 : max(0, timeline.date.timeIntervalSince(touchedAt))
            let askTap = waitingForTouch && age > 1.2
            ZStack(alignment: .bottom) {
                ChristmasStoryScene(index: index, age: age, t: t, starLit: touched, litAge: litAge, onTapStar: lightUp)
                Text(askTap ? "Tap the star!" : scene.text)
                    .font(Theme.font(32, .heavy))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
                    .frame(maxWidth: 940)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.black.opacity(0.35)))
                    .padding(.bottom, isLast ? 170 : 80)
                    .opacity(min(1, age / 0.6))
                    .allowsHitTesting(false)
            }
        }
        .id(index)
        .transition(.opacity)
        .accessibilityAction(named: "Light the star") { if index == touchScene { lightUp() } }
    }

    /// Pictures that pop in one after another and gently bob, and the caption.
    private var emojiScene: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let age = timeline.date.timeIntervalSince(sceneStart)
            VStack(spacing: 40) {
                HStack(spacing: 50) {
                    ForEach(Array(scene.art.enumerated()), id: \.offset) { i, art in
                        let pop = min(1, max(0, (age - Double(i) * 0.35) / 0.45))
                        Text(art)
                            .font(.system(size: i == 1 ? 150 : 120))
                            .scaleEffect(0.3 + 0.7 * pop + 0.04 * sin(t * 1.8 + Double(i)))
                            .offset(y: sin(t * 1.4 + Double(i) * 1.3) * 12)
                            .opacity(pop)
                    }
                }
                .frame(height: 200)
                .accessibilityHidden(true)

                Text(scene.text)
                    .font(Theme.font(36, .heavy))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                    .frame(maxWidth: 900)
                    .opacity(min(1, age / 0.6))
            }
            .padding(.horizontal, 60)
        }
        .id(index)
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)))
    }

    // MARK: The touch scene

    /// After the sentence: "Tap the star to light it up!". It waits for the
    /// finger, with one reminder; after about 20 s the star lights by itself
    /// so nobody gets stuck. Then the lights, gifts and cake play (about 4.6 s).
    private func waitForTouch() async {
        let spoken = Date.now
        while narrator.isSpeaking, Date.now.timeIntervalSince(spoken) < Self.duration(of: scene.text) + 2 {
            try? await Task.sleep(for: .seconds(0.2))
            if Task.isCancelled { return }
        }
        if !touched { narrator.say("Tap the star to light it up!") }
        var waited = 0.0
        while !touched {
            try? await Task.sleep(for: .seconds(0.25))
            if Task.isCancelled { return }
            waited += 0.25
            if waited == 9 { narrator.say("Tap the star!") }
            if waited >= 20 { lightUp() }
        }
        try? await Task.sleep(for: .seconds(4.6))
        if !Task.isCancelled { go(to: index + 1) }
    }

    private func lightUp() {
        guard index == touchScene, !touched else { return }
        touched = true
        touchedAt = .now
        SoundPlayer.shared.play(.sparkle, volume: 0.7)
    }

    /// VoiceOver "Next": on the touch scene, it lights the star first.
    private func next() {
        if waitingForTouch { lightUp() } else { go(to: index + 1) }
    }

    /// Long enough to hear it and read it: about 0.4 s a word, at least 4.5 s.
    static func duration(of text: String) -> Double {
        let words = text.split(separator: " ").count
        return max(4.5, Double(words) * 0.42 + 1.8)
    }

    private func go(to i: Int) {
        guard theme.story.indices.contains(i) else { return }
        // Going back to (or before) the touch scene: it waits for the finger again.
        if let touchScene, i <= touchScene {
            touched = false
            touchedAt = .distantFuture
        }
        withAnimation(.spring(duration: 0.45)) { index = i }
    }

    private func finish() {
        narrator.stop()
        onDone()
    }
}

/// The story's narrator: a calm, ordinary voice (not a fish), if sounds are on.
@MainActor
final class ThemeNarrator {
    private let synth = AVSpeechSynthesizer()

    func say(_ text: String) {
        guard SoundPlayer.shared.soundsOn else { return }
        let u = AVSpeechUtterance(string: text)
        u.rate = 0.46
        u.pitchMultiplier = 1.05
        u.voice = AVSpeechSynthesisVoice(language: "en-IN") ?? AVSpeechSynthesisVoice(language: "en-GB")
        synth.stopSpeaking(at: .immediate)
        synth.speak(u)
    }

    func stop() { synth.stopSpeaking(at: .immediate) }

    var isSpeaking: Bool { synth.isSpeaking }
}

#Preview(traits: .landscapeLeft) {
    ThemeStoryView(theme: .diwali) {}
        .environment(GameState(store: .inMemory()))
}

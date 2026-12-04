import SwiftUI

/// The first time a child opens a feature (or an Aqua Care job), the sea
/// guide explains it ONE small step at a time: one short line, then
/// "Next ▸", then the next line, and "Got it!" on the last. It never shows
/// again for that feature (Dev panel can reset them).
enum FeatureIntro: String {
    case care, inventory, missions, scrapbook, notebook, story, dive, profile, aquaArt, room, feeding, tableView
    case careGlass, careSand, careNet, careWater, careAlgae
    /// My things → 🌍 All my things, the first time it appears (once there's
    /// a second aquarium).
    case allThings
    /// "You made a fish!" (and a plant or decoration): the first time.
    case madeIt, madeItThing

    /// The steps, in order: each is one short, simple line.
    var steps: [String] {
        switch self {
        case .care: ["This is Aqua Care. Here you keep your tank clean.",
                     "These are the jobs. Tap one to start it.",
                     "The yellow tip on the tank always tells you what to do next."]
        case .inventory: ["Here are all your fish, plants and toys.",
                          "Tap here to see your fish, your plants or your toys.",
                          "Tap the brush to change how one looks.",
                          "This shows everything in your tank right now."]
        case .missions: ["These are today's jobs: feeding and cleaning.",
                         "Do them all and it's a Good Day!"]
        case .scrapbook: ["Your Scrapbook keeps your photos, your fish and your stickers.",
                          "Tap My notebook to make a sticker page."]
        case .notebook: ["This is your notebook. Let's make a sticker page!",
                         "Tap Stickers at the top to pick something.",
                         "Then draw round it with your finger, like scissors.",
                         "Stick it anywhere! Drag it to move it. Hold it to lock it.",
                         "Tap Write to write on the page, or Note for a sticky note."]
        case .story: ["Here's Bubbles' story.",
                      "Tap Read to open any part of it."]
        case .dive: ["You're tiny! You're inside your own tank.",
                     "Move this round with your thumb to swim around. Drag anywhere else to look around.",
                     "Hold these to swim up and down.",
                     "Tap Food to feed your fish.",
                     "Tap Wave to call everyone over."]
        case .profile: ["This is you! Your name and your Good Days.",
                        "Tap My Aquariums to see all your aquariums.",
                        "When your aquarium is full, make it bigger here!"]
        case .aquaArt: ["Aqua Art is where you paint your fish and plants."]
        case .room: ["Your tank can come into your room!", "Point the iPad at a table and tap to place it."]
        case .feeding: ["It's meal time!",
                        "Tap the food jar, or shake it, once for each fish.",
                        "Watch them eat! Too much food sinks and makes the water dirty.",
                        "When everyone's eaten, tap Done."]
        case .tableView: ["This is your whole aquarium, on its table!",
                          "Drag left or right to turn it round.",
                          "Pinch to come closer. Tap Straight on to face the front again."]
        case .careGlass: ["Glass job! The glass gets smudgy.",
                          "Pick up the sponge from the soap bucket and rub the dirt.",
                          "Then pick up the wiper and wipe the soap away."]
        case .careSand: ["Sand job! Dirt sinks into the sand.",
                         "Squeeze the green pump 3 times to start the water flowing.",
                         "Then move the tube over each bit of dirt to suck it up."]
        case .careNet: ["Net job! Food nobody ate is floating in the water.",
                        "Drag the net through the water to catch the food.",
                        "Then bring the net to the bin to tip it out."]
        case .careWater: ["Fresh water day! We change a little water each week.",
                          "Pump some old water out, down to the red line.",
                          "Get the new water ready, then pour it in slowly."]
        case .careAlgae: ["Algae job! Green fuzz grows on the glass.",
                          "Pick up the algae scraper and scrape the green bits off."]
        case .madeIt: ["You made a fish! Let's finish it before it swims.",
                       "This is its name. Tap the dice for another name, or the pencil to write your own.",
                       "Drag the eyes and the smile to move them. Tap Eyes for more eyes!",
                       "Slide this to make your fish smaller or bigger in the tank.",
                       "Ready? Tap here and it swims into your tank!"]
        case .madeItThing: ["You made it! Let's finish it before it goes in your tank.",
                            "Slide this to make it smaller or bigger in the tank.",
                            "Tap here to put it in your tank. Then you can hold it and drag it anywhere!"]
        case .allThings: ["New! Now you have more than one aquarium.",
                          "Tap All my creations to see everything you made in all your aquariums.",
                          "Tap Copy here and a copy comes into this aquarium. The one in the other aquarium stays just the same."]
        }
    }

    /// What each step points at (a `guideTarget` name on the screen), or nil
    /// for a step about the whole screen. Same order as `steps`.
    var targets: [String?] {
        switch self {
        case .care: ["careTank", "careJobs", "careTank"]
        case .inventory: ["invList", "invTabs", "invEdit", "invRoom"]
        case .missions: ["missionList", "goodDayCard"]
        case .scrapbook: [nil, "notebookButton"]
        case .dive: [nil, "diveJoystick", "diveUpDown", "diveFood", "diveWave"]
        case .profile: [nil, "myAquariums", "tankSize"]
        case .allThings: [nil, "allThings", "allThings"]
        case .madeIt: [nil, "madeName", "madeEyes", "madeSize", "madeGo"]
        case .madeItThing: [nil, "madeSize", "madeGo"]
        default: []
        }
    }

    func target(_ step: Int) -> String? { step < targets.count ? targets[step] : nil }

    var key: String { "featureIntro.\(rawValue)" }
}

extension View {
    /// Shows the guide's first-time tips for this feature over the screen.
    func featureIntro(_ intro: FeatureIntro) -> some View {
        modifier(FeatureIntroModifier(intro: intro))
    }

    /// For screens whose part changes (like an Aqua Care job): shows the
    /// tips for whichever part is open, the first time it's opened.
    func featureIntro(current intro: FeatureIntro?) -> some View {
        modifier(FeatureIntroModifier(intro: intro))
    }
}

/// While the guide is giving a screen's tips, nothing else shows how to do
/// things: the moving hand hints (`.handHint`) wait. Otherwise the guide
/// talked about one thing while a hand acted out another behind her.
@Observable
final class GuideStage {
    static let shared = GuideStage()
    /// How many tip cards are open (a screen and one of its parts can both have one).
    var tipsShowing = 0
    var isGuiding: Bool { tipsShowing > 0 }
}

private struct FeatureIntroModifier: ViewModifier {
    let intro: FeatureIntro?
    @State private var showing: FeatureIntro?

    func body(content: Content) -> some View {
        content
            // Where the screen's parts are, so each step can point at one.
            .overlayPreferenceValue(GuideTargetKey.self) { anchors in
                if let showing {
                    GeometryReader { proxy in
                        FeatureIntroCard(intro: showing, rects: anchors.mapValues { proxy[$0] }) {
                            UserDefaults.standard.set(true, forKey: showing.key)
                            withAnimation(.easeOut(duration: 0.25)) { self.showing = nil }
                        }
                    }
                    .id(showing)
                    .transition(.opacity)
                }
            }
            // Tell the hand hints to wait while these tips are open.
            .onChange(of: showing) { old, new in
                if old == nil, new != nil { GuideStage.shared.tipsShowing += 1 }
                if old != nil, new == nil { GuideStage.shared.tipsShowing = max(0, GuideStage.shared.tipsShowing - 1) }
            }
            .onDisappear {
                if showing != nil { GuideStage.shared.tipsShowing = max(0, GuideStage.shared.tipsShowing - 1) }
            }
            .onChange(of: intro, initial: true) { _, new in
                guard let new, !UserDefaults.standard.bool(forKey: new.key) else { return }
                Task {
                    try? await Task.sleep(for: .seconds(0.5))
                    withAnimation(.easeOut(duration: 0.3)) { showing = new }
                }
            }
    }
}

/// One step at a time, like the Home tour: the screen goes dark except the
/// part being explained (a yellow ring and a pointing hand on it), and the
/// guide says one short line away from it. "Next ▸", then "Got it!".
private struct FeatureIntroCard: View {
    let intro: FeatureIntro
    /// Where each named part of the screen is (in this view's space).
    var rects: [String: CGRect] = [:]
    var onDone: () -> Void

    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    @State private var step = 0
    @State private var talkingUntil = Date.now
    /// Waited 3 seconds and the part never appeared: show the tip anyway
    /// (never stuck hidden).
    @State private var gaveUpWaiting = false

    private var guide: GuideKind { GuideKind(rawValue: guideRaw) ?? .turtle }

    /// This step points at a part that isn't on the screen yet (it's still
    /// appearing): wait for it, so the guide never talks about a button the
    /// child can't see.
    private var waitingForTarget: Bool {
        guard let name = intro.target(step), !gaveUpWaiting else { return false }
        return rects[name] == nil
    }

    var body: some View {
        let steps = intro.steps
        let last = step >= steps.count - 1
        let rect = intro.target(step).flatMap { rects[$0] }
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    // Dark everywhere except the part being shown.
                    Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.55)))
                        if let rect {
                            context.blendMode = .destinationOut
                            let hole = rect.insetBy(dx: -12, dy: -12)
                            context.fill(Path(roundedRect: hole, cornerRadius: min(28, min(hole.width, hole.height) / 2)), with: .color(.black))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(perform: next)

                    if let rect {
                        RoundedRectangle(cornerRadius: min(28, min(rect.width, rect.height) / 2) + 12)
                            .stroke(Theme.sunshine, lineWidth: 5)
                            .frame(width: rect.width + 24 + CGFloat(sin(t * 4)) * 5, height: rect.height + 24 + CGFloat(sin(t * 4)) * 5)
                            .position(x: rect.midX, y: rect.midY)
                            .allowsHitTesting(false)
                        hand(for: rect, in: geo.size, time: t)
                            .allowsHitTesting(false)
                    }

                    // The guide, on the side away from the part being shown.
                    let low = (rect?.midY ?? 0) < geo.size.height * 0.55
                    VStack(alignment: .leading, spacing: 10) {
                        GuideSpeaker(kind: guide, text: steps[min(step, steps.count - 1)],
                                     time: t, talking: timeline.date < talkingUntil, size: 130, fontSize: 22)
                            .frame(maxWidth: 720, alignment: .leading)
                            .animation(.spring(duration: 0.3), value: step)
                        HStack(spacing: 12) {
                            if steps.count > 1 {
                                // Little dots: how many steps, and where you are.
                                HStack(spacing: 6) {
                                    ForEach(steps.indices, id: \.self) { i in
                                        Circle().fill(i == step ? Theme.sunshine : .white.opacity(0.6))
                                            .frame(width: 10, height: 10)
                                    }
                                }
                            }
                            // Hear it again.
                            Button(action: speak) {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                    .frame(width: 52, height: 52)
                                    .background(Circle().fill(Theme.cream))
                                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Say it again")
                            Button(last ? "Got it!" : "Next ▸", action: next)
                                .buttonStyle(.chunky)
                        }
                        .padding(.leading, 140)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: low ? .bottomLeading : .topLeading)
                    .padding(30)
                    .animation(.spring(duration: 0.35), value: step)
                }
            }
        }
        .ignoresSafeArea()
        // Hidden (and silent) until the part it's about has appeared.
        .opacity(waitingForTarget ? 0 : 1)
        .allowsHitTesting(!waitingForTarget)
        .animation(.easeOut(duration: 0.25), value: waitingForTarget)
        .onChange(of: step, initial: true) { _, _ in
            gaveUpWaiting = false
            if !waitingForTarget { speak() }
            let now = step
            Task {
                try? await Task.sleep(for: .seconds(3))
                if step == now, waitingForTarget { gaveUpWaiting = true }
            }
        }
        .onChange(of: waitingForTarget) { _, waiting in if !waiting { speak() } }
        .onDisappear { GuideVoice.shared.stop() }
    }

    /// The pointing hand, on whichever side of the part has room.
    @ViewBuilder
    private func hand(for rect: CGRect, in size: CGSize, time t: Double) -> some View {
        if rect.width > size.width * 0.5 || rect.height > size.height * 0.6 {
            // A big area (the tank, a list): the hand points at its middle from below.
            PointingHand(direction: .up, size: 56, time: t).position(x: rect.midX, y: min(size.height - 60, rect.midY + 40))
        } else if rect.midX > size.width * 0.7 {
            PointingHand(direction: .right, size: 56, time: t).position(x: rect.minX - 60, y: rect.midY)
        } else if rect.midX < size.width * 0.3 {
            PointingHand(direction: .left, size: 56, time: t).position(x: rect.maxX + 60, y: rect.midY)
        } else if rect.midY > size.height * 0.5 {
            PointingHand(direction: .down, size: 56, time: t).position(x: rect.midX, y: rect.minY - 56)
        } else {
            PointingHand(direction: .up, size: 56, time: t).position(x: rect.midX, y: rect.maxY + 56)
        }
    }

    private func next() {
        if step >= intro.steps.count - 1 {
            GuideVoice.shared.stop()
            onDone()
        } else {
            SoundPlayer.shared.play(.bubble, volume: 0.4)
            step += 1
        }
    }

    /// Says the current tip. The first one waits a moment: the screen behind
    /// is still opening (and whatever was talking before stops as it goes),
    /// which used to cut the tip off before it was heard.
    private func speak() {
        let steps = intro.steps
        guard step < steps.count else { return }
        let said = step
        Task { @MainActor in
            if said == 0 { try? await Task.sleep(for: .seconds(0.6)) }
            guard said == step else { return }
            let mode = GuideVoiceMode(rawValue: voiceRaw) ?? .recorded
            let d = GuideVoice.shared.say(GuideLine(id: "intro_\(intro.rawValue)_\(said)", text: steps[said]), guide: guide, mode: mode)
            talkingUntil = .now.addingTimeInterval(mode == .bubbles ? 1.2 : max(0.5, d - 0.3))
        }
    }
}

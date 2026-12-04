import SwiftUI

/// The last step for a fish (coloured or drawn): give it a name (type it or
/// say it) and, for a new fish, pick what it's like. Then it comes alive.
struct FishFinishView: View {
    let fish: Fish
    var isNew: Bool
    /// The fish exactly as it was just coloured or drawn.
    var preview: Fish
    var onBack: () -> Void
    var onDone: () -> Void

    @Environment(GameState.self) private var game
    @State private var name = ""
    @State private var personality: Personality?
    @State private var listener = NameListener()
    @FocusState private var nameFocused: Bool
    @State private var spoken: StoryLine?

    /// Bubbles (the story's fish) is always called Bubbles: his screen just
    /// shows him swimming with "Let it swim!", no name to type.
    private var isBubbles: Bool { fish.kind == .bubbles }

    private var cleaned: String? { GameRules.cleanedName(name) }

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                StudioTopBar(title: isBubbles ? "Here's \(fish.name)!" : "Name your fish", step: isBubbles ? "Done" : "Name", onBack: back)
                // The fish gets most of the screen; the name only needs a narrow side.
                HStack(alignment: .top, spacing: 22) {
                    portraitCard
                    VStack(alignment: .leading, spacing: 18) {
                        if isBubbles {
                            Text(fish.name)
                                .font(Theme.font(44, .heavy))
                            Text("All coloured in! Spin him round, then let him swim.")
                                .font(Theme.font(20, .bold))
                                .foregroundStyle(Theme.ink.opacity(0.75))
                        } else {
                            nameRow
                        }
                        if isNew && !isBubbles { personalityPicker }
                        Spacer(minLength: 0)
                        Button(action: finish) {
                            Label(cleaned == nil ? "Give it a name" : "Let it swim!", systemImage: "fish.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.chunky)
                        .disabled(cleaned == nil)
                    }
                    .frame(width: 380)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
        .onAppear {
            name = fish.name
            personality = fish.personality ?? (isNew ? nil : fish.traits)
        }
        .onDisappear { listener.reset() }
        .onChange(of: listener.partialName) { _, heard in
            if let heard { name = heard }
        }
        .onChange(of: listener.state) { _, state in
            if case .heard(let heard) = state { spoken = AquaArtStory.named(heard) }
        }
    }

    /// The fish, big, swimming in place (2D).
    private var portraitCard: some View {
        ZStack {
            FishPictureView(fish: preview, scale: 1.3)
                .padding(.top, 60)
            VStack {
                TalkingBubble(line: spoken ?? (isBubbles
                    ? StoryLine(text: "Wow, look at my colours! Thank you!", feeling: .excited)
                    : StoryLine(text: "What's my name? Type it, or say it out loud!", feeling: .excited)))
                    .frame(maxWidth: 460, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .allowsHitTesting(false)
                Spacer()
                HintChip(text: "Drag to spin me round!")
                    .allowsHitTesting(false)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .chunkyCard(cornerRadius: 30, shadow: 8)
    }

    private var nameRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Its name").font(Theme.font(22))
            HStack(spacing: 12) {
                TextField("Name", text: $name)
                    .font(Theme.font(26, .bold))
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .onSubmit { if let cleaned { spoken = AquaArtStory.named(cleaned) } }
                    .padding(.horizontal, 22)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(Capsule().fill(.white))
                    .overlay(Capsule().strokeBorder(cleaned == nil ? Theme.alertRed : Theme.ink, lineWidth: 3))
                    .accessibilityLabel("Fish name")
                micButton
            }
            micStatus
        }
    }

    private var micButton: some View {
        let listening = listener.state == .listening
        return Button {
            if listening {
                listener.stop()
            } else {
                nameFocused = false
                Task { await listener.start() }
            }
        } label: {
            Image(systemName: listening ? "waveform" : "mic.fill")
                .font(.system(size: 24, weight: .bold))
                .symbolEffect(.variableColor.iterative, isActive: listening)
                .foregroundStyle(listening ? .white : Theme.ink)
                .frame(width: 60, height: 60)
                .background(Circle().fill(listening ? Theme.alertRed : Theme.sunshine))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                .background(Circle().fill(Theme.ink).offset(y: 4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(listening ? "Stop listening" : "Say the name out loud")
    }

    @ViewBuilder
    private var micStatus: some View {
        switch listener.state {
        case .listening:
            Text("Listening… say the name!").font(Theme.font(16, .bold))
        case .heard(let heard):
            Text("I heard “\(heard)”!").font(Theme.font(16, .bold))
        case .failed(let message):
            Text(message).font(Theme.font(15, .bold)).foregroundStyle(Theme.alertRed)
        case .idle:
            EmptyView()
        }
    }

    private var personalityPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What is it like?").font(Theme.font(22))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                ForEach(Personality.allCases) { p in
                    let selected = p == personality
                    Button { personality = p } label: {
                        HStack(spacing: 10) {
                            Text(p.emoji).font(.system(size: 28))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.title).font(Theme.font(17))
                                Text(p.blurb)
                                    .font(Theme.font(12, .bold))
                                    .foregroundStyle(Theme.ink.opacity(0.65))
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .frame(height: 70)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(selected ? Theme.sunshine.opacity(0.5) : Theme.cream))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(selected ? Theme.ink : Theme.ink.opacity(0.25), lineWidth: selected ? 4 : 2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(p.title). \(p.blurb)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .animation(.spring(duration: 0.3), value: personality)
    }

    private func back() {
        listener.reset()
        onBack()
    }

    private func finish() {
        listener.reset()
        nameFocused = false
        game.renameFish(fish.id, to: name)
        // A new fish nobody gave a personality to is playful.
        if isNew { game.setPersonality(fish.id, personality ?? .playful) }
        onDone()
    }
}

/// A fish as a flat picture in its own shape (or its own drawing), fitted to a width.
struct FishPortrait: View {
    var fish: Fish
    var width: CGFloat

    var body: some View {
        if let png = fish.art, let image = ArtImageCache.image(png) {
            let aspect = max(0.2, ArtImageCache.aspect(png))
            TimelineView(.animation(paused: fish.face == nil)) { timeline in
                image
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: width / aspect)
                    .overlay {
                        if let face = fish.face {
                            DrawnFaceView(face: face, size: CGSize(width: width, height: width / aspect),
                                          time: timeline.date.timeIntervalSinceReferenceDate)
                        }
                    }
            }
        } else {
            let stretch = fish.bodyShape.stretch
            let scale = width / (BubblesFishView.box.width * max(1, stretch.width))
            BubblesFishView(paint: fish.paint, strokes: fish.strokes, outlineDone: fish.hasOutline,
                            ownOutline: fish.ownOutline ?? false, scale: scale)
                .scaleEffect(x: stretch.width, y: stretch.height)
        }
    }
}

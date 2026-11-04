import PencilKit
import SwiftUI

/// Aqua Art: colour your fish. Fill a whole part with one tap, or paint
/// freely with a brush or crayon (finger or Apple Pencil).
/// Prototypes: 1-Onboarding-04a/04b-paint-fish.html, 2-Daily-15-aquaart.html
struct AquaArtView: View {
    let fishID: Fish.ID
    /// Called after "Let it swim!" and the jump-in scene, with the Moti earned.
    /// The presenter closes Aqua Art (without animation, so the camera's dive
    /// into the water flows straight into the home tank).
    var onFinish: (Int) -> Void = { _ in }

    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss

    private enum Phase { case painting, comingAlive, releasing }
    @State private var phase = Phase.painting
    @State private var earned = 0

    @State private var name = ""
    @State private var listener = NameListener()
    @FocusState private var nameFocused: Bool

    @State private var paint = FishPaint()
    @State private var drawing = PKDrawing()
    @State private var history: [Snapshot] = []
    @State private var tool: ArtTool = .fill
    @State private var size: BrushSize = .medium
    @State private var colorHex: UInt32 = Palette.colors[0].hex
    @State private var showSample = false
    @State private var lastPainted: FishPaint.Part?

    /// Has the child earned the clean outline yet?
    @State private var outlineDone = false
    /// How much of the dotted outline is traced (0…1).
    @State private var traced = 0.0
    
    // Bubbles feels alive: where he looks, how he reacts, what he says.
    @State private var lookAt: CGPoint?
    @State private var lookResetTask: Task<Void, Never>?
    @State private var reaction: Reaction?
    @State private var giggling = false
    @State private var giggleTask: Task<Void, Never>?
    @State private var spoken: StoryLine?
    @State private var sayTask: Task<Void, Never>?
    @State private var remembered: Set<FishPaint.Part> = []

    /// A Fill splash in progress: the colour spreads, then it's saved.
    @State private var activeSplash: ActiveSplash?
    @State private var splashTask: Task<Void, Never>?
    
    /// The painting as the Magic mirror sees it (strokes are packed only when
    /// a stroke ends, not on every finger move).
    @State private var mirrorStrokes: Data?
    @State private var showMirror3D = false
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let splashDuration = 0.55

    private struct ActiveSplash {
        let part: FishPaint.Part
        let color: UInt32
        let origin: CGPoint
        let start: Date

        func frame(at date: Date) -> BubblesFishView.Splash {
            let progress = min(1, max(0, date.timeIntervalSince(start) / AquaArtView.splashDuration))
            return .init(part: part, color: color, origin: origin, progress: progress)
        }
    }
    private struct Snapshot {
        let paint: FishPaint
        let drawing: PKDrawing
        let outlineDone: Bool
    }

    private var snapshot: Snapshot { Snapshot(paint: paint, drawing: drawing, outlineDone: outlineDone) }
    private var tracingReady: Bool { traced >= OutlineTracing.goal }

    private var hasPainted: Bool { !paint.isBlank || !drawing.strokes.isEmpty }
    private var savedName: String { game.data.fish.first { $0.id == fishID }?.name ?? "Bubbles" }
    /// The typed name if it's usable, otherwise the saved one.
    private var fishName: String { GameRules.cleanedName(name) ?? savedName }

    var body: some View {
        ZStack {
            // The painting stays underneath while the fish comes alive over it.
            if phase != .releasing {
                paintingScreen
                    .transition(.move(edge: .leading))
            }
            if phase == .comingAlive, let fish = game.data.fish.first(where: { $0.id == fishID }) {
                ComesAliveScene(fish: fish) {
                    // Leapt off the top: slide on to the aquarium.
                    withAnimation(.easeInOut(duration: 0.7)) { phase = .releasing }
                }
                .transition(.opacity)
            }
            if phase == .releasing, let fish = game.data.fish.first(where: { $0.id == fishID }) {
                ReleaseScene(fish: fish) { onFinish(earned) }
                    .transition(.move(edge: .trailing))
            }
        }
        .statusBarHidden()
        .onAppear(perform: load)
        .onDisappear { listener.reset() }
        .onChange(of: listener.partialName) { _, heard in
            if let heard { name = heard }
        }
        .onChange(of: listener.state) { _, state in
            if case .heard(let heard) = state { say(AquaArtStory.named(heard)) }
        }
    }

    private var paintingScreen: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(spacing: 18) {
                topBar
                HStack(alignment: .top, spacing: 22) {
                    toolPanel.frame(width: 300)
                    canvasCard
                }
                bottomBar
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
        .onChange(of: drawing) { _, new in
            traced = OutlineTracing.tracedFraction(of: new)
            mirrorStrokes = new.strokes.isEmpty ? nil : new.dataRepresentation()
        }
        // Traced enough and picked the Fill tool: that's "colour me!" too.
        .onChange(of: tool) { _, new in
            if new == .fill && tracingReady { finishOutline() }
        }
        .sensoryFeedback(.success, trigger: tracingReady) { _, ready in ready && !outlineDone }
        .sensoryFeedback(.success, trigger: outlineDone) { _, done in done }
        .sensoryFeedback(.impact(weight: .light), trigger: paint)
        .fullScreenCover(isPresented: $showMirror3D) {
            Fish3DViewer(fish: mirrorFish)
        }
    }

    // MARK: Top and bottom bars

    private var topBar: some View {
        HStack(spacing: 14) {
            Button { dismiss() } label: {
                Image(systemName: "arrow.left")
                    .font(.system(size: 22, weight: .heavy))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Theme.cream))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                    .background(Circle().fill(Theme.ink).offset(y: 5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to the tank")

            Text("Aqua Art").font(Theme.font(34))
            Label("Colour \(fishName)", systemImage: "star")
                .font(Theme.font(16, .bold))
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(Capsule().fill(Theme.sunshine))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
            Spacer()
            StatusPill(value: game.data.moti, label: "Moti") { MotiIcon() }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 14) {
            Text("Name your fish").font(Theme.font(20))
            TextField("Name", text: $name)
                .font(Theme.font(22, .bold))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit(greetName)
                .padding(.horizontal, 22)
                .frame(width: 200, height: 52)
                .background(Capsule().fill(.white))
                .overlay(Capsule().strokeBorder(GameRules.cleanedName(name) == nil ? Theme.alertRed : Theme.ink, lineWidth: 3))
                .accessibilityLabel("Fish name")
            micButton
            micStatus
            Spacer()
            Button("Back") { dismiss() }
                .buttonStyle(.chunkySecondary)
            Button(action: finish) {
                Label(hasPainted ? "Let it swim!" : "Paint one part first", systemImage: "fish.fill")
            }
            .buttonStyle(.chunky)
            .disabled(!hasPainted)
        }
    }

    // MARK: Say the name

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
                .font(.system(size: 22, weight: .bold))
                .symbolEffect(.variableColor.iterative, isActive: listening)
                .foregroundStyle(listening ? .white : Theme.ink)
                .frame(width: 52, height: 52)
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
                .lineLimit(2).frame(maxWidth: 220, alignment: .leading)
        case .idle:
            EmptyView()
        }
    }

    // MARK: Tools panel (navy, left)

    private var toolPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            panelLabel("Tools")
            HStack(spacing: 10) {
                ForEach(ArtTool.allCases) { t in
                    PanelButton(systemImage: t.systemImage, isSelected: tool == t) { tool = t }
                        .accessibilityLabel(t.title)
                }
            }

            HStack(spacing: 14) {
                Text("Size").font(Theme.font(16, .bold)).foregroundStyle(.white)
                ForEach(BrushSize.allCases) { s in
                    Button { size = s } label: {
                        Circle()
                            .fill(.white)
                            .frame(width: s.dot, height: s.dot)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(size == s ? Color(hex: 0x164C6E) : .clear))
                            .overlay(Circle().strokeBorder(size == s ? Theme.sunshine : .clear, lineWidth: 3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Brush size \(s.title)")
                }
            }
            .opacity(tool == .fill ? 0.35 : 1)
            .disabled(tool == .fill)

            panelLabel("Colours")
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(56), spacing: 12), count: 4), spacing: 12) {
                ForEach(Palette.colors, id: \.hex) { swatch in
                    Button { colorHex = swatch.hex } label: {
                        Circle()
                            .fill(Color(hex: swatch.hex))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                            .padding(colorHex == swatch.hex ? 5 : 0)
                            .overlay(Circle().strokeBorder(colorHex == swatch.hex ? Theme.sunshine : .clear, lineWidth: 4))
                            .frame(width: 56, height: 56)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.name + (colorHex == swatch.hex ? ", selected" : ""))
                }
            }

            Spacer(minLength: 4)

            // The Magic mirror lives in the panel's free space: always in view,
            // close to the left hand, and it never covers the fish. It hides
            // while the big 3D viewer is open, so only one 3D view renders.
            HStack {
                Spacer()
                if !showMirror3D && phase == .painting {
                    MagicMirror(fish: mirrorFish, size: 116) { showMirror3D = true }
                        .equatable()
                }
                Spacer()
            }
            .frame(height: 116 + 14)

            Spacer(minLength: 4)

            HStack(spacing: 10) {
                Button { undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .disabled(history.isEmpty)
                Button("Start again") { startAgain() }
                    .disabled(!hasPainted)
            }
            .buttonStyle(PanelTextButtonStyle())
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.ink))
    }

    private func panelLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(Theme.font(14, .heavy))
            .tracking(1)
            .foregroundStyle(.white.opacity(0.8))
    }

    // MARK: The fish to colour (white card, middle)

    private var canvasCard: some View {
        GeometryReader { geo in
            let box = BubblesFishView.box
            let k = min(geo.size.width / box.width, geo.size.height / box.height) * 0.78
            let fishSize = CGSize(width: box.width * k, height: box.height * k)
            // A point inside the fish frame → the fish's own SVG coordinates.
            let toFish = { (p: CGPoint) in CGPoint(x: p.x / k + box.minX, y: p.y / k + box.minY) }

            ZStack {
                // 1. Colours and the outline (tap a part here with the Fill tool).
                //    He blinks every few seconds and watches your finger.
                TimelineView(.animation) { timeline in
                    BubblesFishView(paint: paint, outlineDone: outlineDone, mood: faceMood, scale: k,
                                    lookAt: lookAt, blink: Self.isBlinking(at: timeline.date),
                                    splash: activeSplash?.frame(at: timeline.date))
                }
                .contentShape(FishSilhouette())
                .onTapGesture { location in
                    fillPart(at: toFish(location))
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { look(at: toFish($0.location)) }
                        .onEnded { _ in lookSoon() }
                )

                // 2. Free painting, kept inside the fish (with a little extra
                //    room so lines traced on the dotted outline stay whole)
                PaintCanvas(
                    drawing: $drawing,
                    tool: pencilKitTool,
                    zoom: k,
                    onTouch: { point in
                        if let point { look(at: toFish(point)) } else { lookSoon() }
                    },
                    onStroke: { before in
                        history.append(Snapshot(paint: paint, drawing: before, outlineDone: outlineDone))
                        lastPainted = nil
                        strokeEnded()
                    }
                )
                .frame(width: fishSize.width, height: fishSize.height)
                .mask(FishSilhouette(padding: BubblesFishView.artPadding))
                .allowsHitTesting(tool != .fill)

                // 3. Only the face goes over the strokes, with the same eyes.
                TimelineView(.periodic(from: .now, by: 0.05)) { timeline in
                    BubblesFishView(paint: paint, mood: faceMood, scale: k, layer: .faceOnly,
                                    lookAt: lookAt, blink: Self.isBlinking(at: timeline.date))
                }
                .allowsHitTesting(false)
            }
            .frame(width: fishSize.width, height: fishSize.height)
            // Apple Pencil hover (and the mouse in the simulator) moves his eyes too.
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let point): look(at: toFish(point))
                case .ended: lookSoon()
                }
            }
            // Wiggle, squish, hop or shimmy when a part gets colour.
            .keyframeAnimator(initialValue: ReactionPose(), trigger: reaction) { content, pose in
                content
                    .rotationEffect(.degrees(pose.angle))
                    .scaleEffect(x: 1 + pose.squash, y: 1 - pose.squash)
                    .offset(x: pose.shimmy, y: pose.hop)
            } keyframes: { _ in
                let amount = reaction?.kind.amounts ?? .none
                KeyframeTrack(\.angle) {
                    CubicKeyframe(amount.angle, duration: 0.08)
                    CubicKeyframe(-amount.angle, duration: 0.12)
                    CubicKeyframe(amount.angle * 0.6, duration: 0.12)
                    CubicKeyframe(0, duration: 0.18)
                }
                KeyframeTrack(\.squash) {
                    CubicKeyframe(amount.squash, duration: 0.1)
                    CubicKeyframe(-amount.squash * 0.6, duration: 0.15)
                    CubicKeyframe(0, duration: 0.2)
                }
                KeyframeTrack(\.hop) {
                    CubicKeyframe(-amount.hop, duration: 0.18)
                    SpringKeyframe(0, duration: 0.35, spring: .bouncy)
                }
                KeyframeTrack(\.shimmy) {
                    CubicKeyframe(amount.shimmy, duration: 0.06)
                    CubicKeyframe(-amount.shimmy, duration: 0.08)
                    CubicKeyframe(amount.shimmy, duration: 0.08)
                    CubicKeyframe(0, duration: 0.08)
                }
            }
            .position(x: geo.size.width / 2, y: geo.size.height / 2 + 20)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(fishName) outline to colour")
        }
        .overlay(alignment: .topLeading) {
            TalkingBubble(line: currentLine)
                .frame(maxWidth: 440, alignment: .leading)
                .padding(.leading, 26)
                .padding(.top, 22)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .topTrailing) {
            VStack(alignment: .trailing, spacing: 12) {
                Button(showSample ? "Hide" : "Show me") { withAnimation(.spring(duration: 0.3)) { showSample.toggle() } }
                    .buttonStyle(.chunkySecondary)
                if showSample { sampleCard.transition(.scale(scale: 0.8, anchor: .topTrailing).combined(with: .opacity)) }
            }
            .padding(16)
        }
        
        .overlay(alignment: .bottom) {
            if !outlineDone {
                traceBar
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.4), value: outlineDone)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.ink).offset(y: 8))
    }

    private var sampleCard: some View {
        VStack(spacing: 6) {
            BubblesFishView(paint: .classic, outlineDone: true, scale: 0.55)
            Text("Copy this, or make your own!")
                .font(Theme.font(14, .bold))
        }
        .padding(12)
        .chunkyCard(cornerRadius: 20, shadow: 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("A coloured example fish to copy")
    }

    /// Trace progress and the "Colour me!" button, under the fish.
    private var traceBar: some View {
        let shown = min(1, traced / OutlineTracing.goal)
        return HStack(spacing: 16) {
            Image(systemName: tracingReady ? "checkmark.seal.fill" : "scribble.variable")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(tracingReady ? Theme.leaf : Theme.ink)
            VStack(alignment: .leading, spacing: 4) {
                Text(tracingReady ? "Outline done!" : "Outline traced: \(Int(shown * 100))%")
                    .font(Theme.font(17, .bold))
                    .contentTransition(.numericText())
                ProgressView(value: shown)
                    .tint(tracingReady ? Theme.leaf : Theme.sunshine)
                    .frame(width: 190)
                    .animation(.easeOut(duration: 0.3), value: shown)
            }
            Button {
                finishOutline()
                tool = .fill
            } label: {
                Label("Colour me!", systemImage: "paintbrush.fill")
            }
            .buttonStyle(.chunky)
            .phaseAnimator([false, true]) { button, grow in
                button.scaleEffect(tracingReady && grow ? 1.08 : 1)
            } animation: { _ in .easeInOut(duration: 0.6) }
            .accessibilityHint(tracingReady ? "Your outline becomes clean and you can colour" : "Skip tracing and start colouring")
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.vertical, 10)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
    }

    // MARK: Bubbles feels alive
    /// The fish exactly as painted right now (not saved yet), for the Magic mirror.
    private var mirrorFish: Fish {
        var fish = game.data.fish.first { $0.id == fishID } ?? .newBubbles()
        fish.paint = paint
        fish.strokes = mirrorStrokes
        fish.outlineDone = outlineDone
        if let typed = GameRules.cleanedName(name) { fish.name = typed }
        return fish
    }

    /// What Bubbles says: a one-off line (a memory, your name) for a few
    /// seconds, otherwise whatever fits where you are in the story.
    private var currentLine: StoryLine {
        spoken ?? AquaArtStory.line(tool: tool, outlineDone: outlineDone, traced: traced,
                                    tracingReady: tracingReady, paint: paint,
                                    hasStrokes: !drawing.strokes.isEmpty)
    }

    /// Worried while pale, giggly right after being coloured.
    private var faceMood: BubblesFishView.Mood {
        if giggling { return .giggle }
        if paint.isBlank && drawing.strokes.isEmpty && !outlineDone { return .worried }
        return .normal
    }

    /// A quick blink about every 4 seconds.
    private static func isBlinking(at date: Date) -> Bool {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4.2) < 0.18
    }

    private func look(at point: CGPoint) {
        lookResetTask?.cancel()
        lookAt = point
    }

    /// After the finger lifts he keeps looking there a moment, then back at you.
    private func lookSoon() {
        lookResetTask?.cancel()
        lookResetTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { lookAt = nil }
        }
    }

    private func say(_ line: StoryLine) {
        spoken = line
        sayTask?.cancel()
        sayTask = Task {
            try? await Task.sleep(for: .seconds(3.5))
            if !Task.isCancelled { spoken = nil }
        }
    }

    /// The part reacts, Bubbles giggles, and the first time it remembers something.
    private func react(to part: FishPaint.Part?) {
        guard let part else { return }
        reaction = Reaction(kind: part.reaction)
        giggleTask?.cancel()
        giggling = true
        giggleTask = Task {
            try? await Task.sleep(for: .seconds(0.9))
            if !Task.isCancelled { giggling = false }
        }
        if !remembered.contains(part) {
            remembered.insert(part)
            say(AquaArtStory.memory(for: part))
        }
    }

    /// A brush or crayon stroke just ended where he was looking.
    private func strokeEnded() {
        guard tool != .eraser, let lookAt else { return }
        react(to: BubblesFishView.part(at: lookAt))
    }

    private func greetName() {
        if let cleaned = GameRules.cleanedName(name) { say(AquaArtStory.named(cleaned)) }
    }

    // MARK: Actions

    private var pencilKitTool: any PKTool {
        let color = UIColor(hex: colorHex)
        switch tool {
        case .fill, .brush: return PKInkingTool(.marker, color: color, width: size.width)
        case .crayon: return PKInkingTool(.crayon, color: color, width: size.width)
        case .eraser: return PKEraserTool(.bitmap, width: size.width * 1.5)
        }
    }

    private func fillPart(at point: CGPoint) {
        guard tool == .fill, let part = BubblesFishView.part(at: point) else { return }
        // A quick second tap: finish the splash that's still spreading first.
        commitSplash()
        history.append(snapshot)
        lastPainted = part
        react(to: part)

        if reduceMotion {
            paint.colors[part] = colorHex
            return
        }
        // The colour spreads from the finger like ink in water, then it's saved.
        activeSplash = ActiveSplash(part: part, color: colorHex, origin: point, start: .now)
        splashTask = Task {
            try? await Task.sleep(for: .seconds(Self.splashDuration))
            if !Task.isCancelled { commitSplash() }
        }
    }

    /// Saves the colour of a splash that's spreading (or already done).
    private func commitSplash() {
        splashTask?.cancel()
        splashTask = nil
        guard let splash = activeSplash else { return }
        paint.colors[splash.part] = splash.color
        activeSplash = nil
    }

    /// Throws away a splash that hasn't finished (Undo, Start again).
    private func cancelSplash() {
        splashTask?.cancel()
        splashTask = nil
        activeSplash = nil
    }

    /// The child's rough tracing snaps into the clean outline (Undo brings
    /// their tracing back).
    private func finishOutline() {
        guard !outlineDone else { return }
        history.append(snapshot)
        drawing = OutlineTracing.removingTracingStrokes(from: drawing)
        outlineDone = true
    }

    private func undo() {
        cancelSplash()
        guard let last = history.popLast() else { return }
        paint = last.paint
        drawing = last.drawing
        outlineDone = last.outlineDone
        say(AquaArtStory.undo)
    }

    private func startAgain() {
        cancelSplash()
        history.append(snapshot)
        paint = FishPaint()
        drawing = PKDrawing()
        outlineDone = false
    }

    private func load() {
        guard let fish = game.data.fish.first(where: { $0.id == fishID }) else { return }
        name = fish.name
        paint = fish.paint
        outlineDone = fish.hasOutline
        if let data = fish.strokes, let saved = try? PKDrawing(data: data) {
            drawing = saved
        }
        traced = OutlineTracing.tracedFraction(of: drawing)
        mirrorStrokes = fish.strokes
    }

    private func finish() {
        listener.reset()
        nameFocused = false
        game.renameFish(fishID, to: name)
        // The fish always swims with a clean outline.
        // Don't lose a colour that's still spreading.
        commitSplash()
        // The fish always swims with a clean outline.
        finishOutline()
        let strokes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        earned = game.paintFish(fishID, paint: paint, strokes: strokes, outlineDone: true)
        // Slide the painting away and the aquarium in.
        // The drawing comes alive in 3D, then leaps into the aquarium.
        // (With Reduce Motion on, go straight to the aquarium.)
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.7)) { phase = .releasing }
        } else {
            withAnimation(.easeInOut(duration: 0.3)) { phase = .comingAlive }
        }
    }
}

// MARK: - Tools, sizes, colours

enum ArtTool: String, CaseIterable, Identifiable {
    case fill, brush, crayon, eraser
    var id: String { rawValue }

    var title: String {
        switch self {
        case .fill: "Fill"
        case .brush: "Brush"
        case .crayon: "Crayon"
        case .eraser: "Eraser"
        }
    }

    var systemImage: String {
        switch self {
        case .fill: "drop.fill"
        case .brush: "paintbrush.pointed.fill"
        case .crayon: "pencil.tip"
        case .eraser: "eraser.fill"
        }
    }
}

enum BrushSize: CaseIterable, Identifiable {
    case small, medium, large
    var id: Self { self }
    var title: String { self == .small ? "S" : self == .medium ? "M" : "L" }
    /// Width in the fish's drawing box (the canvas zooms it up on screen).
    var width: CGFloat { self == .small ? 5 : self == .medium ? 11 : 20 }
    var dot: CGFloat { self == .small ? 10 : self == .medium ? 18 : 26 }
}

enum Palette {
    struct Swatch { let name: String; let hex: UInt32 }
    /// The 8 colours from the prototype, plus white and three soft extras.
    static let colors: [Swatch] = [
        Swatch(name: "Orange", hex: 0xFF8A4C), Swatch(name: "Yellow", hex: 0xFFC93C),
        Swatch(name: "Pink", hex: 0xFF5C8A), Swatch(name: "Purple", hex: 0x8E7CF0),
        Swatch(name: "Aqua", hex: 0x4FC3D9), Swatch(name: "Green", hex: 0x5CC46B),
        Swatch(name: "Blue", hex: 0x5B8DEF), Swatch(name: "Brown", hex: 0xA0673A),
        Swatch(name: "White", hex: 0xFFFFFF), Swatch(name: "Peach", hex: 0xFF9E80),
        Swatch(name: "Lemon", hex: 0xFFE27A), Swatch(name: "Mint", hex: 0x7FE0C4),
    ]
}

// MARK: - Small panel controls

private struct PanelButton: View {
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(isSelected ? Theme.sunshine : Theme.cream))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isSelected ? .white : .clear, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct PanelTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PanelTextButtonBody(configuration: configuration)
    }
}

private struct PanelTextButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(Theme.font(17, .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(Capsule().fill(configuration.isPressed ? Color(hex: 0x164C6E) : .clear))
            .overlay(Capsule().strokeBorder(.white.opacity(0.85), lineWidth: 2.5))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

#Preview(traits: .landscapeLeft) {
    let game = GameState(store: .inMemory())
    return AquaArtView(fishID: game.bubbles!.id).environment(game)
}

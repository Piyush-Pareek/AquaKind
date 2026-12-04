import PencilKit
import SwiftUI

/// Aqua Art: colour your fish. Fill a whole part with one tap, or paint
/// freely with a brush or crayon (finger or Apple Pencil).
/// Prototypes: 1-Onboarding-04a/04b-paint-fish.html, 2-Daily-15-aquaart.html
struct AquaArtView: View {
    /// Called after "Plant it in my tank", with the plant and the Moti earned.
    var onPlanted: (PlantKind, Int) -> Void
    /// Called after "Let it swim!" and the jump-in scene, with the fish and
    /// the Moti earned. The presenter closes Aqua Art (without animation, so
    /// the camera's dive into the water flows straight into the home tank).
    var onFinish: (Fish.ID, Int) -> Void

    /// Which fish is being coloured (nil while choosing).
    @State private var fishID: Fish.ID?
    /// "Who shall we colour today?": pick a fish, make a new one, or a plant.
    @State private var choosing: Bool
    /// A fish made just now: it leaves the tank again if you go back unfinished.
    @State private var isNewFish = false

    /// - Parameter fishID: open straight on this fish; nil asks which one first.
    init(fishID: Fish.ID? = nil,
         onPlanted: @escaping (PlantKind, Int) -> Void = { _, _ in },
         onFinish: @escaping (Fish.ID, Int) -> Void = { _, _ in }) {
        _fishID = State(initialValue: fishID)
        _choosing = State(initialValue: fishID == nil)
        self.onPlanted = onPlanted
        self.onFinish = onFinish
    }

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
    @State private var colorHex: UInt32 = 0xFF8A4C // orange
    
    @State private var showSample = false
    /// First time colouring Bubbles: the sea guide shows the first steps.
    @State private var artGuideOn = false
    @State private var pickedColour = false
    @State private var lastPainted: FishPaint.Part?

    /// Has the child earned the clean outline yet?
    @State private var outlineDone = false
    /// How much of the dotted outline is traced (0…1).
    @State private var traced = 0.0
    /// The child traced the outline and kept their own lines (no app outline).
    @State private var ownOutline = false
    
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
    @State private var confirmStartAgain = false
    
    // Plants
    private enum ArtMode { case fish, plants }
    @State private var mode = ArtMode.fish
    @State private var plantKind = PlantKind.tallWeed
    @State private var plantPaint = PlantPaint()
    @State private var plantHistory: [PlantPaint] = []
    @State private var plantSplash: ActivePlantSplash?
    @State private var plantSplashTask: Task<Void, Never>?

    // The tank window: the fish watching you make their plant.
    @State private var windowBig = false
    @State private var windowLook: CGPoint?
    @State private var friendMoment: FriendMoment?
    @State private var askBubbles: [AskBubble] = []
    @State private var askTask: Task<Void, Never>?
    @State private var lastLoved: UInt32?
    @State private var wish: Wish?
    @State private var wishTask: Task<Void, Never>?
    private struct ActivePlantSplash {
        let part: PlantPart
        let color: UInt32
        let origin: CGPoint
        let start: Date

        func frame(at date: Date) -> PlantView.Splash {
            let progress = min(1, max(0, date.timeIntervalSince(start) / AquaArtView.splashDuration))
            return .init(part: part, color: color, origin: origin, progress: progress)
        }
    }
    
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
        let ownOutline: Bool
    }

    private var snapshot: Snapshot {
        Snapshot(paint: paint, drawing: drawing, outlineDone: outlineDone, ownOutline: ownOutline)
    }
    /// The shape (outline) of the fish being coloured.
    private var shape: FishShape { game.data.fish.first { $0.id == fishID }?.bodyShape ?? .bubbly }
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
                ReleaseScene(fish: fish) { onFinish(fish.id, earned) }
                    .transition(.move(edge: .trailing))
            }
            if choosing {
                FishChooser(onPick: pick, onNew: makeNewFish, onPlants: pickPlants, onClose: close)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: choosing)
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
                    if mode == .fish {
                        canvasCard.guideTarget("artFish")
                    } else {
                        plantCard
                    }
                }
                if mode == .fish {
                    bottomBar
                } else {
                    plantBottomBar
                }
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
            // (Their own lines become the outline. They traced it, so it's theirs!)
            if mode == .fish && new == .fill && tracingReady { finishOutline(keepMine: true) }
        }
        // The guide shows the first steps the first time Bubbles is coloured.
        .overlayPreferenceValue(GuideTargetKey.self) { anchors in
            if artGuideOn, mode == .fish, phase == .painting, paint.isBlank {
                GeometryReader { proxy in
                    ArtGuideOverlay(step: !outlineDone ? .trace : !pickedColour ? .colour : .fill,
                                    targets: anchors.mapValues { proxy[$0] })
                }
            }
        }
        .onAppear {
            artGuideOn = mode == .fish && fishID != nil && fishID == game.bubbles?.id && (game.bubbles?.isBlank ?? false)
        }
        .onChange(of: colorHex) { _, _ in pickedColour = true }
        .sensoryFeedback(.impact(weight: .light), trigger: plantPaint)
        // Picking a colour one of the fish loves makes that fish flip with joy.
        .onChange(of: colorHex) { _, new in
            guard mode == .plants, new != lastLoved,
                  let friend = TankFriend.lovePriority.first(where: { inTank.contains($0) && $0.loves(bubblesPaint: paint).contains(new) })
            else { return }
            lastLoved = new
            friendMoment = FriendMoment(friend: friend, kind: .love)
            say(friend.loveLine(color: new, name: friendName(friend)))
        }
        .sensoryFeedback(.success, trigger: tracingReady) { _, ready in ready && !outlineDone }
        .sensoryFeedback(.success, trigger: outlineDone) { _, done in done }
        .sensoryFeedback(.impact(weight: .light), trigger: paint)
        .fullScreenCover(isPresented: $showMirror3D) {
            Fish3DViewer(fish: mirrorFish)
        }
        .alert("Start again?", isPresented: $confirmStartAgain) {
            Button("Start again", role: .destructive) { startAgain() }
            Button("Keep painting", role: .cancel) {}
        } message: {
            Text(mode == .fish
                 ? "All of \(fishName)'s colours will be washed away. You can still tap Undo after."
                 : "Your plant's colours will be washed away. You can still tap Undo after.")
        }
    }

    // MARK: Top and bottom bars

    private var topBar: some View {
        HStack(spacing: 14) {
            Button { close() } label: {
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
            modeSwitch
            Button(action: openChooser) {
                Label("My fish", systemImage: "fish.circle.fill")
            }
            .buttonStyle(.chunkySecondary)
            .accessibilityHint("Colour another fish, or make a new one")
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
            Button("Back") { close() }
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
        VStack(alignment: .leading, spacing: 12) {
            // Tools: a picture AND a word, so they're easy to tell apart.
            HStack(spacing: 8) {
                ForEach(mode == .fish ? ArtTool.allCases : [.fill, .eraser]) { t in
                    ToolButton(tool: t, isSelected: tool == t) {
                        withAnimation(.spring(duration: 0.3)) { tool = t }
                    }
                }
            }

            // Sizes only matter when brushing, so they only show up then.
            if tool != .fill && mode == .fish {
                sizePicker
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            currentColour

            // 15 colours (black, grey and red too) and a rainbow for ANY colour.
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(48), spacing: 8), count: 4), spacing: 8) {
                ForEach(Palette.colors, id: \.hex) { swatch in
                    ColourSwatch(swatch: swatch, isSelected: colorHex == swatch.hex) {
                        withAnimation(.spring(duration: 0.25)) { colorHex = swatch.hex }
                    }
                }
                MoreColours(colorHex: $colorHex)
            }
            .guideTarget("artPalette")

            Spacer(minLength: 4)

            // The Magic mirror lives in the panel's free space. It hides while
            // the big 3D viewer (or the fish chooser) is open: one 3D view at a time.
            HStack {
                Spacer()
                if mode == .plants {
                    // The fish watch through the tank window (unless it's big).
                    if !windowBig { tankWindow(size: 104) }
                } else if !showMirror3D && !choosing && phase == .painting {
                    MagicMirror(fish: mirrorFish, size: 104) { showMirror3D = true }
                        .equatable()
                }
                Spacer()
            }
            .frame(height: 104 + 14)

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                Button { undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .disabled(mode == .fish ? history.isEmpty : plantHistory.isEmpty)
                Button { confirmStartAgain = true } label: { Label("Start again", systemImage: "arrow.counterclockwise") }
                    .disabled(mode == .fish ? !hasPainted : plantPaint.isBlank)
            }
            .buttonStyle(PanelTextButtonStyle())
        }
        .padding(18)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.ink))
    }

    /// Small, medium, large, each shown as a dot in the colour you're using.
    private var sizePicker: some View {
        HStack(spacing: 10) {
            Text("Size")
                .font(Theme.font(15, .bold))
                .foregroundStyle(.white.opacity(0.85))
            ForEach(BrushSize.allCases) { s in
                Button { size = s } label: {
                    Circle()
                        .fill(Color(hex: colorHex))
                        .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5))
                        .frame(width: s.dot, height: s.dot)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(size == s ? Color(hex: 0x164C6E) : .clear))
                        .overlay(Circle().strokeBorder(size == s ? Theme.sunshine : .clear, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Brush size \(s.title)")
                .accessibilityAddTraits(size == s ? .isSelected : [])
            }
        }
    }

    /// A big "Painting with: Green", so it's always clear what's on the brush.
    private var currentColour: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(hex: colorHex))
                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text("Painting with")
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(.white.opacity(0.75))
                Text(Palette.swatch(for: colorHex)?.name ?? "My own colour")
                    .font(Theme.font(19))
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
            }
        }
        .accessibilityElement(children: .combine)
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
            let stretch = shape.stretch
            // Room for the stretched shape (Zippy is long, Puffy is tall).
            let k = min(geo.size.width / (box.width * stretch.width),
                        geo.size.height / (box.height * stretch.height)) * 0.78
            let fishSize = CGSize(width: box.width * k, height: box.height * k)
            // A point inside the fish frame → the fish's own SVG coordinates.
            let toFish = { (p: CGPoint) in CGPoint(x: p.x / k + box.minX, y: p.y / k + box.minY) }

            ZStack {
                // 1. Colours and the outline (tap a part here with the Fill tool).
                //    He blinks every few seconds and watches your finger.
                TimelineView(.animation) { timeline in
                    BubblesFishView(paint: paint, outlineDone: outlineDone, ownOutline: ownOutline,
                                    mood: faceMood, scale: k,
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
                        history.append(Snapshot(paint: paint, drawing: before, outlineDone: outlineDone, ownOutline: ownOutline))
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
            // The shape the child picked. Strokes stay in the normal box, so
            // they still line up with the 3D fish's texture.
            .scaleEffect(x: stretch.width, y: stretch.height)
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

    /// Trace progress, then the one-time choice: keep your own lines, or make
    /// them neat. Each fish does this once, when it's new.
    private var traceBar: some View {
        let shown = min(1, traced / OutlineTracing.goal)
        return HStack(spacing: 14) {
            Image(systemName: tracingReady ? "checkmark.seal.fill" : "scribble.variable")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(tracingReady ? Theme.leaf : Theme.ink)
            VStack(alignment: .leading, spacing: 4) {
                Text(tracingReady ? "Outline done!" : "Trace the dots: \(Int(shown * 100))%")
                    .font(Theme.font(17, .bold))
                    .contentTransition(.numericText())
                ProgressView(value: shown)
                    .tint(tracingReady ? Theme.leaf : Theme.sunshine)
                    .frame(width: 170)
                    .animation(.easeOut(duration: 0.3), value: shown)
            }
            if tracingReady {
                Button {
                    finishOutline(keepMine: true)
                    tool = .fill
                } label: {
                    Label("Keep my lines", systemImage: "scribble")
                }
                .buttonStyle(.chunky)
                .accessibilityHint("Your own lines become the fish's outline")
                Button {
                    finishOutline(keepMine: false)
                    tool = .fill
                } label: {
                    Label("Make it neat", systemImage: "sparkles")
                }
                .buttonStyle(.chunkySecondary)
                .accessibilityHint("Your lines turn into a clean outline")
            } else {
                Button {
                    finishOutline(keepMine: false)
                    tool = .fill
                } label: {
                    Label("Skip, colour me!", systemImage: "paintbrush.fill")
                }
                .buttonStyle(.chunky)
                .guideTarget("artSkip")
                .accessibilityHint("Skip tracing and start colouring")
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.vertical, 10)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
    }

    // MARK: Fish or plants

    /// 🐟 Fish | 🌿 Plants: one big switch, like iPad apps use.
    private var modeSwitch: some View {
        HStack(spacing: 4) {
            modeButton(.fish, title: fishName, icon: "fish.fill", fill: Theme.sunshine)
            modeButton(.plants, title: "Plants", icon: "leaf.fill", fill: Theme.mint)
        }
        .padding(4)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
    }

    private func modeButton(_ target: ArtMode, title: String, icon: String, fill: Color) -> some View {
        Button { switchMode(to: target) } label: {
            Label(title, systemImage: icon)
                .font(Theme.font(17, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(Capsule().fill(mode == target ? fill : .clear))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(mode == target ? .isSelected : [])
    }

    private func switchMode(to new: ArtMode) {
        guard new != mode else { return }
        commitSplash()
        commitPlantSplash()
        withAnimation(.spring(duration: 0.35)) { mode = new }
        tool = .fill
        if new == .plants && wish == nil { scheduleWish(after: nil, delay: 2.5) }
        
    }

    // MARK: Plants

    /// The plant to colour, with the plant cards on the right.
    private var plantCard: some View {
        HStack(spacing: 0) {
            GeometryReader { geo in
                let box = PlantView.box
                let k = min(geo.size.width / box.width, (geo.size.height - 90) / box.height) * 0.95
                let plantSize = CGSize(width: box.width * k, height: box.height * k)
                TimelineView(.animation(paused: plantSplash == nil)) { timeline in
                    PlantView(kind: plantKind, paint: plantPaint, scale: k,
                              splash: plantSplash?.frame(at: timeline.date))
                }
                .frame(width: plantSize.width, height: plantSize.height)
                .contentShape(Rectangle())
                .onTapGesture { location in
                    tapPlant(at: CGPoint(x: location.x / k + box.minX, y: location.y / k + box.minY))
                }
                .modifier(ReactionAnimation(reaction: reaction))
                // When the tank window is big, the plant moves right to make room.
                .position(x: windowBig ? 258 + (geo.size.width - 258) / 2 : geo.size.width / 2,
                          y: geo.size.height - plantSize.height / 2 - 12)
            }
            plantPicker
                .padding(16)
        }
        .overlay(alignment: .bottomLeading) {
            if windowBig {
                tankWindow(size: 240)
                    .padding(.leading, 18)
                    .padding(.bottom, 24)
                    .transition(.scale(scale: 0.4, anchor: .bottomLeading).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            // "Ask the fish": one colour bubble from each fish. Pop one!
            HStack(spacing: 28) {
                ForEach(askBubbles) { bubble in
                    AskBubbleView(bubble: bubble, name: friendName(bubble.friend)) { pop(bubble) }
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                }
            }
            .padding(.top, 118)
            .padding(.trailing, 172) // keep clear of the plant cards
        }
        .overlay(alignment: .topLeading) {
            TalkingBubble(line: spoken ?? AquaArtStory.plantLine(kind: plantKind, paint: plantPaint, tool: tool))
                .frame(maxWidth: 420, alignment: .leading)
                .padding(.leading, 26)
                .padding(.top, 22)
                .allowsHitTesting(false)
        }
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.ink).offset(y: 8))
    }

    /// Three big cards: which plant, and where it will grow in the tank.
    private var plantPicker: some View {
        VStack(spacing: 12) {
            ForEach(PlantKind.allCases) { kind in
                let selected = kind == plantKind
                Button { pickPlant(kind) } label: {
                    VStack(spacing: 4) {
                        PlantView(kind: kind, paint: selected ? plantPaint : savedPlantPaint(kind), scale: 0.17)
                        Text(kind.title).font(Theme.font(15))
                        Text(kind.spot)
                            .font(Theme.font(11, .bold))
                            .foregroundStyle(Theme.ink.opacity(0.65))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(width: 140, height: 150)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(selected ? Theme.mint.opacity(0.35) : Theme.cream))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(selected ? Theme.leafDark : Theme.ink.opacity(0.25), lineWidth: selected ? 4 : 2))
                    .scaleEffect(selected ? 1.04 : 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(kind.title). \(kind.spot)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(.spring(duration: 0.3), value: plantKind)
    }

    private var plantBottomBar: some View {
        HStack(spacing: 14) {
            Button(action: askTheFish) {
                Label("Ask the fish", systemImage: "bubble.left.and.bubble.right.fill")
            }
            .buttonStyle(.chunkySecondary)
            if let wish {
                wishChip(wish)
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer()
            Button("Back") { close() }
                .buttonStyle(.chunkySecondary)
            Button(action: plantIt) {
                Label(plantPaint.isBlank ? "Colour a part first" : "Plant it in my tank", systemImage: "leaf.fill")
            }
            .buttonStyle(.chunky)
            .disabled(plantPaint.isBlank)
        }
    }

    /// The colours of the plant of this kind already in the tank (or none).
    private func savedPlantPaint(_ kind: PlantKind) -> PlantPaint {
        game.data.plants.first { $0.kind == kind }?.paint ?? PlantPaint()
    }

    private func pickPlant(_ kind: PlantKind) {
        guard kind != plantKind else { return }
        commitPlantSplash()
        plantKind = kind
        // A plant already in the tank opens with its colours, to recolour it.
        plantPaint = savedPlantPaint(kind)
        plantHistory = []
    }

    private func tapPlant(at point: CGPoint) {
        guard let part = PlantShapes.part(at: point, for: plantKind) else { return }
        // Bubbles, in the tank window (to the left), looks over at this part.
        windowLook = CGPoint(x: 320, y: (point.y + 260) * 0.35)
        commitPlantSplash()

        if tool == .eraser {
            guard plantPaint.colors[part] != nil else { return }
            plantHistory.append(plantPaint)
            plantPaint.colors[part] = nil
            reaction = Reaction(kind: .shimmy)
            return
        }

        plantHistory.append(plantPaint)
        reaction = Reaction(kind: part == .tips ? .hop : .wiggle)
        if plantPaint.colors[part] == nil {
            say(AquaArtStory.plantPartLine(part, kind: plantKind))
        }
        if reduceMotion {
            plantPaint.colors[part] = colorHex
            plantPartColoured(part, colorHex)
            return
        }
        plantSplash = ActivePlantSplash(part: part, color: colorHex, origin: point, start: .now)
        plantSplashTask = Task {
            try? await Task.sleep(for: .seconds(Self.splashDuration))
            if !Task.isCancelled { commitPlantSplash() }
        }
    }

    private func commitPlantSplash() {
        plantSplashTask?.cancel()
        plantSplashTask = nil
        guard let splash = plantSplash else { return }
        plantPaint.colors[splash.part] = splash.color
        plantSplash = nil
        plantPartColoured(splash.part, splash.color)    }

    private func plantIt() {
        commitPlantSplash()
        let earned = game.plant(plantKind, paint: plantPaint)
        onPlanted(plantKind, earned)
    }
    // MARK: The fish in the tank window

    private func tankWindow(size: CGFloat) -> some View {
        TankWindow(fish: windowFish, others: otherFish, plants: game.data.plants.filter(\.isInTank),
                   decor: game.data.decor, sand: game.data.tankLook.sand.color,
                   size: size, isBig: windowBig, lookAt: windowLook, moment: friendMoment) {
            withAnimation(.spring(duration: 0.45)) { windowBig.toggle() }
            // Growing the window: Bubbles squishes his face on the glass.
            if windowBig { friendMoment = FriendMoment(friend: .bubbles, kind: .squish) }
        }
    }

    /// The child's other real fish, who watch from the tank window.
    private var otherFish: [Fish] {
        Array(game.fishInTank.filter { $0.id != windowFish.id }.prefix(2))
    }

    /// The fish at the front of the tank window: the real Bubbles (as the
    /// child painted him), or the fish being painted if it's Bubbles himself.
    private var windowFish: Fish {
        if mirrorFish.kind == .bubbles && fishID != nil { return mirrorFish }
        return game.bubbles ?? mirrorFish
    }

    /// Bubbles plus the friends that are really in the tank.
    private var inTank: [TankFriend] {
        [.bubbles] + (otherFish.count > 0 ? [.pip] : []) + (otherFish.count > 1 ? [.mishti] : [])
    }

    private func friendName(_ friend: TankFriend) -> String {
        switch friend {
        case .bubbles: fishName
        case .pip: otherFish.first?.name ?? friend.name
        case .mishti: otherFish.count > 1 ? otherFish[1].name : friend.name
        }
    }

    private func colourName(_ hex: UInt32) -> String {
        Palette.swatch(for: hex)?.name ?? "this colour"
    }

    /// Each fish blows a bubble with a colour it loves.
    private func askTheFish() {
        withAnimation(.spring(duration: 0.4)) {
            askBubbles = inTank.map { friend in
                AskBubble(friend: friend, color: friend.loves(bubblesPaint: paint).randomElement() ?? 0xFF8A4C)
            }
        }
        friendMoment = FriendMoment(friend: nil, kind: .cheer)
        say(StoryLine(text: "We each blew you a colour bubble! Pop one!", feeling: .excited))
        askTask?.cancel()
        askTask = Task {
            try? await Task.sleep(for: .seconds(12))
            if !Task.isCancelled { withAnimation { askBubbles = [] } }
        }
    }

    /// Popping a bubble picks that fish's favourite colour.
    private func pop(_ bubble: AskBubble) {
        withAnimation(.spring(duration: 0.3)) { askBubbles.removeAll { $0.id == bubble.id } }
        lastLoved = bubble.color
        colorHex = bubble.color
        friendMoment = FriendMoment(friend: bubble.friend, kind: .love)
        say(bubble.friend.loveLine(color: bubble.color, name: friendName(bubble.friend)))
    }

    /// A plant part just got its colour: the fish cheer, and a wish may come true.
    private func plantPartColoured(_ part: PlantPart, _ color: UInt32) {
        guard let wish, wish.part == part, wish.color == color else {
            friendMoment = FriendMoment(friend: nil, kind: .cheer)
            return
        }
        game.grantWish()
        friendMoment = FriendMoment(friend: wish.friend, kind: .love)
        say(StoryLine(text: "\(friendName(wish.friend)): You made my wish come true! +1 sticker", feeling: .love))
        withAnimation(.spring(duration: 0.3)) { self.wish = nil }
        scheduleWish(after: wish.friend, delay: 5)
    }

    private func scheduleWish(after previous: TankFriend?, delay: Double) {
        wishTask?.cancel()
        wishTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.4)) {
                wish = Wish.make(after: previous, bubblesPaint: paint, among: inTank)
            }
        }
    }

    /// "✨ Pip wishes for blue tips ●". Tapping it picks that colour.
    private func wishChip(_ wish: Wish) -> some View {
        Button { colorHex = wish.color } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                Text("\(friendName(wish.friend)) wishes for \(colourName(wish.color).lowercased()) \(wish.part.title(for: plantKind))")
                    .font(Theme.font(16, .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Circle()
                    .fill(Color(hex: wish.color))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                    .frame(width: 22, height: 22)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(Capsule().fill(Theme.lemon))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Picks that colour for you")
    }

    // MARK: Bubbles feels alive
    /// The fish exactly as painted right now (not saved yet), for the Magic mirror.
    private var mirrorFish: Fish {
        var fish = game.data.fish.first { $0.id == fishID } ?? .newBubbles()
        fish.paint = paint
        fish.strokes = mirrorStrokes
        fish.outlineDone = outlineDone
        fish.ownOutline = ownOutline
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

    /// The one-time outline choice. Keep my lines: the child's tracing IS the
    /// outline. Make it neat: their tracing snaps into the clean outline.
    /// (Undo brings back what was there.)
    private func finishOutline(keepMine: Bool) {
        guard !outlineDone else { return }
        history.append(snapshot)
        if !keepMine { drawing = OutlineTracing.removingTracingStrokes(from: drawing) }
        ownOutline = keepMine
        outlineDone = true
    }

    private func undo() {
        if mode == .plants {
            plantSplashTask?.cancel()
            plantSplash = nil
            if let last = plantHistory.popLast() {
                plantPaint = last
                say(AquaArtStory.undo)
            }
            return
        }
        cancelSplash()
        guard let last = history.popLast() else { return }
        paint = last.paint
        drawing = last.drawing
        outlineDone = last.outlineDone
        ownOutline = last.ownOutline
        say(AquaArtStory.undo)
    }

    private func startAgain() {
        if mode == .plants {
            plantSplashTask?.cancel()
            plantSplash = nil
            plantHistory.append(plantPaint)
            plantPaint = PlantPaint()
            return
        }
        cancelSplash()
        history.append(snapshot)
        paint = FishPaint()
        // The outline was chosen once and stays. Only the colours wash away
        // (the child's own traced lines stay if they're the outline).
        drawing = ownOutline ? OutlineTracing.tracingStrokes(in: drawing) : PKDrawing()
    }

    /// Shows a fish's saved painting (also when switching to another fish).
    private func load() {
        guard let fish = game.data.fish.first(where: { $0.id == fishID }) else { return }
        cancelSplash()
        name = fish.name
        paint = fish.paint
        outlineDone = fish.hasOutline
        ownOutline = fish.ownOutline ?? false
        drawing = fish.strokes.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
        traced = OutlineTracing.tracedFraction(of: drawing)
        mirrorStrokes = fish.strokes
        history = []
        remembered = []
        lastPainted = nil
        spoken = nil
    }

    private func finish() {
        guard let fishID else { return }
        listener.reset()
        nameFocused = false
        game.renameFish(fishID, to: name)
        // Don't lose a colour that's still spreading.
        commitSplash()
        // The fish always swims with an outline: their own lines if they traced it.
        finishOutline(keepMine: tracingReady)
        let strokes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        earned = game.paintFish(fishID, paint: paint, strokes: strokes, outlineDone: true, ownOutline: ownOutline)
        isNewFish = false
        // The drawing comes alive in 3D, then leaps into the aquarium.
        // (With Reduce Motion on, go straight to the aquarium.)
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.7)) { phase = .releasing }
        } else {
            withAnimation(.easeInOut(duration: 0.3)) { phase = .comingAlive }
        }
    }

    // MARK: Choosing a fish

    /// Back to the tank. A new fish that wasn't finished leaves again.
    private func close() {
        if isNewFish, let fishID { game.removeFish(fishID) }
        dismiss()
    }

    /// "My fish": keep what's painted, then choose again.
    private func openChooser() {
        keepPainting()
        choosing = true
    }

    /// Saves the painting on the current fish before switching to another.
    private func keepPainting() {
        guard let fishID else { return }
        commitSplash()
        if hasPainted {
            game.renameFish(fishID, to: name)
            let strokes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
            _ = game.paintFish(fishID, paint: paint, strokes: strokes,
                               outlineDone: outlineDone, ownOutline: ownOutline)
            isNewFish = false
        } else if isNewFish {
            game.removeFish(fishID)
            isNewFish = false
            self.fishID = nil
        }
    }

    private func pick(_ id: Fish.ID) {
        fishID = id
        isNewFish = false
        load()
        mode = .fish
        tool = .fill
        choosing = false
    }

    /// A brand-new fish: its shape and personality are chosen, it joins the
    /// tank, and the child traces its outline (once) and colours it.
    private func makeNewFish(shape: FishShape, personality: Personality) {
        var fish = Fish(name: newFishName(), kind: .round, paint: FishPaint())
        fish.shape = shape
        fish.personality = personality
        guard game.addFish(fish) else { return }
        pick(fish.id)
        isNewFish = true
        say(StoryLine(text: "Hi, I'm \(fish.name)! Trace my dots, then give me colours!", feeling: .excited))
    }

    private func pickPlants() {
        if fishID == nil, let bubbles = game.bubbles {
            pick(bubbles.id)
        } else {
            choosing = false
        }
        switchMode(to: .plants)
    }

    /// A friendly name to start with (the child can change it).
    private func newFishName() -> String {
        let taken = Set(game.data.fish.map(\.name))
        let names = ["Sunny", "Golu", "Pari", "Chiku", "Tara", "Neela", "Laddoo", "Bijli", "Coco", "Jalebi"]
        return names.first { !taken.contains($0) } ?? "Friend"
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
    /// The word under the tool's picture. "Rubber" is what kids in India call an eraser.
    var label: String {
        switch self {
        case .fill: "Fill"
        case .brush: "Brush"
        case .crayon: "Crayon"
        case .eraser: "Rubber"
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
    struct Swatch {
        let name: String
        let hex: UInt32
        /// Light colours get a dark tick when chosen, dark ones a white tick.
        var isLight = false
    }

    /// In rainbow order, so colours are easy to find:
    /// red and warm → greens → blues → purple and pink → brown, grey, black, white.
    static let colors: [Swatch] = [
        Swatch(name: "Red", hex: 0xE84545), Swatch(name: "Orange", hex: 0xFF8A4C),
        Swatch(name: "Peach", hex: 0xFF9E80, isLight: true), Swatch(name: "Yellow", hex: 0xFFC93C, isLight: true),
        Swatch(name: "Lemon", hex: 0xFFE27A, isLight: true), Swatch(name: "Green", hex: 0x5CC46B),
        Swatch(name: "Mint", hex: 0x7FE0C4, isLight: true), Swatch(name: "Aqua", hex: 0x4FC3D9),
        Swatch(name: "Blue", hex: 0x5B8DEF), Swatch(name: "Purple", hex: 0x8E7CF0),
        Swatch(name: "Pink", hex: 0xFF5C8A), Swatch(name: "Brown", hex: 0xA0673A),
        Swatch(name: "Grey", hex: 0x9AA5B1, isLight: true), Swatch(name: "Black", hex: 0x1F1F24),
        Swatch(name: "White", hex: 0xFFFFFF, isLight: true),
    ]

    static func swatch(for hex: UInt32) -> Swatch? {
        colors.first { $0.hex == hex }
    }
}

// MARK: - Small panel controls

/// A tool with its picture and its name underneath.
private struct ToolButton: View {
    let tool: ArtTool
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: tool.systemImage)
                    .font(.system(size: 22, weight: .bold))
                Text(tool.label)
                    .font(Theme.font(12, .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(Theme.ink)
            .frame(width: 58, height: 64)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(isSelected ? Theme.sunshine : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isSelected ? .white : .clear, lineWidth: 3))
            .scaleEffect(isSelected ? 1.05 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// One colour. The chosen one gets a yellow ring and a tick.
private struct ColourSwatch: View {
    let swatch: Palette.Swatch
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(Color(hex: swatch.hex))
                .overlay {
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 18, weight: .black))
                            .foregroundStyle(swatch.isLight ? Theme.ink : .white)
                    }
                }
                .padding(isSelected ? 4 : 0)
                // A thin ring so dark colours (black!) show on the navy panel.
                .overlay(Circle().strokeBorder(.white.opacity(isSelected ? 0 : 0.35), lineWidth: 1.5))
                .overlay(Circle().strokeBorder(isSelected ? Theme.sunshine : .clear, lineWidth: 4))
                .frame(width: 48, height: 48)
                .scaleEffect(isSelected ? 1.08 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(swatch.name)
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

/// The last swatch: a rainbow that opens the iPad's full colour picker
/// (grid, spectrum and sliders), for any colour at all.
private struct MoreColours: View {
    @Binding var colorHex: UInt32

    var body: some View {
        let custom = Palette.swatch(for: colorHex) == nil
        ColorPicker("More colours", selection: Binding(
            get: { Color(hex: colorHex) },
            set: { colorHex = $0.hex }
        ), supportsOpacity: false)
        .labelsHidden()
        .scaleEffect(1.75)
        .frame(width: 48, height: 48)
        .overlay(Circle().strokeBorder(custom ? Theme.sunshine : .clear, lineWidth: 4).allowsHitTesting(false))
        .accessibilityLabel("More colours")
    }
}

extension Color {
    /// The colour as 0xRRGGBB, the way paint is saved.
    var hex: UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }
        return byte(r) << 16 | byte(g) << 8 | byte(b)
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

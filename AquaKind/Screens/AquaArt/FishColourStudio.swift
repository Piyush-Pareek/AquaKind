import PencilKit
import SwiftUI

/// Colour an outline fish: tap a part to fill it, or paint on top with a
/// brush, crayon or pencil. Tracing the dotted outline first is the child's
/// choice: they can start colouring straight away.
/// Then: name it (and, for a new fish, say what it's like) → it comes alive.
struct FishColourStudio: View {
    let fishID: Fish.ID
    /// Made just now in the hub: it leaves the tank again if the child goes back.
    var isNew: Bool
    var onBack: () -> Void
    /// The fish has jumped into the tank (with the stars earned).
    var onDone: (Fish.ID, Int) -> Void

    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase { case painting, naming, comingAlive, releasing }
    @State private var phase = Phase.painting
    @State private var earned = 0

    @State private var paint = FishPaint()
    @State private var drawing = PKDrawing()
    @State private var history: [Snapshot] = []
    @State private var future: [Snapshot] = []
    @State private var tool: ArtTool = .fill
    @State private var size: BrushSize = .medium
    /// Black to start: tracing the outline looks right in black.
    @State private var colorHex: UInt32 = 0x1F1F24

    /// First time colouring a fish: the guide shows how (see ArtGuide.swift).
    @State private var coachOn = false
    @State private var coachDone: Set<String> = []
    @State private var pickedColour = false

    // Zoom in to colour small bits; the hand button moves the zoomed page.
    @State private var canvasZoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var panStart: CGSize?
    @State private var zoomStart: CGFloat?
    @State private var moving = false

    @State private var outlineDone = false
    @State private var traced = 0.0
    @State private var ownOutline = false

    // Bubbles feels alive: where he looks, how he reacts, what he says.
    @State private var lookAt: CGPoint?
    @State private var lookResetTask: Task<Void, Never>?
    @State private var reaction: Reaction?
    @State private var giggling = false
    @State private var giggleTask: Task<Void, Never>?
    @State private var spoken: StoryLine?
    /// Bubbles' own voice for his lines.
    @State private var fishVoice = FishSpeaker()
    @State private var sayTask: Task<Void, Never>?
    @State private var remembered: Set<FishPaint.Part> = []

    @State private var activeSplash: ActiveSplash?
    @State private var splashTask: Task<Void, Never>?
    private static let splashDuration = 0.55

    private struct ActiveSplash {
        let part: FishPaint.Part
        let color: UInt32
        let origin: CGPoint
        let start: Date

        func frame(at date: Date) -> BubblesFishView.Splash {
            let progress = min(1, max(0, date.timeIntervalSince(start) / FishColourStudio.splashDuration))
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

    private var fish: Fish? { game.data.fish.first { $0.id == fishID } }
    private var shape: FishShape { fish?.bodyShape ?? .bubbly }
    private var fishName: String { fish?.name ?? "Bubbles" }
    private var tracingReady: Bool { traced >= OutlineTracing.goal }
    private var hasPainted: Bool { !paint.isBlank || !drawing.strokes.isEmpty }

    var body: some View {
        ZStack {
            if phase == .painting || phase == .comingAlive {
                paintingScreen
            }
            if phase == .naming, let fish {
                FishFinishView(fish: fish, isNew: isNew, preview: previewFish,
                               onBack: { withAnimation(.spring(duration: 0.4)) { phase = .painting } },
                               onDone: letItSwim)
                    .transition(.move(edge: .trailing))
            }
            if phase == .comingAlive, let fish {
                ComesAliveScene(fish: fish) {
                    withAnimation(.easeInOut(duration: 0.7)) { phase = .releasing }
                }
                .transition(.opacity)
            }
            if phase == .releasing, let fish {
                ReleaseScene(fish: fish) { onDone(fish.id, earned) }
                    .transition(.move(edge: .trailing))
            }
        }
        .onAppear(perform: load)
    }

    private var paintingScreen: some View {
        StudioScaffold(
            title: isNew ? "Colour your new fish" : "Colour \(fishName)",
            step: "1 Colour · 2 Name",
            onBack: back,
            tools: ArtTool.fishColouring, tool: $tool, size: $size, colorHex: $colorHex,
            canUndo: !history.isEmpty, canClear: hasPainted,
            onUndo: undo, onClear: startAgain,
            canRedo: !future.isEmpty, onRedo: redo,
            nextTitle: hasPainted ? "Next: name it" : "Colour a part first",
            canGoNext: hasPainted, onNext: goToNaming
        ) {
            canvasCard
        }
        .onChange(of: drawing) { _, new in
            traced = OutlineTracing.tracedFraction(of: new)
        }
        .onChange(of: colorHex) { _, _ in pickedColour = true }
        .onChange(of: canvasZoom) { _, z in if z <= 1.01 { withAnimation(.spring(duration: 0.3)) { pan = .zero } } }
        .sensoryFeedback(.success, trigger: tracingReady) { _, ready in ready && !outlineDone }
        .sensoryFeedback(.impact(weight: .light), trigger: paint)
        // The guide shows how, the first time a fish is coloured.
        .artCoach(coachStep, onFinished: coachFinished)
        // Every time the outline is still dotted and untouched: a finger
        // shows how to trace round the dots.
        .overlayPreferenceValue(GuideTargetKey.self) { anchors in
            if coachStep == nil, phase == .painting, !outlineDone, drawing.strokes.isEmpty, let anchor = anchors["artFishBody"] {
                GeometryReader { proxy in
                    let r = proxy[anchor]
                    TimelineView(.animation) { timeline in
                        GestureHand(motion: .trace(r.insetBy(dx: r.width * 0.04, dy: r.height * 0.08)),
                                    time: timeline.date.timeIntervalSinceReferenceDate)
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }

    // MARK: The guide (first time only)

    /// Tools → Brush → trace the dots → keep/neaten → colour → Fill → tap a part.
    /// Each step is over as soon as the child has done it.
    private var coachStep: ArtCoachStep? {
        guard coachOn, phase == .painting else { return nil }
        if !coachDone.contains("tools") { return ArtCoach.tools(ArtTool.fishColouring) }
        if !outlineDone && !coachDone.contains("trace") {
            if tracingReady { return ArtCoach.keepLines }
            if !tool.hasSize || tool == .eraser { return ArtCoach.pickBrushToTrace }
            return ArtCoach.trace
        }
        if !coachDone.contains(ArtCoach.colourIt.id) { return ArtCoach.colourIt }
        return nil
    }

    private func coachFinished(_ id: String) {
        coachDone.insert(id)
        if id == ArtCoach.colourIt.id {
            ArtCoach.markSeen(ArtCoach.colourKey)
            coachOn = false
        }
    }

    // MARK: The fish to colour

    private var canvasCard: some View {
        GeometryReader { geo in
            let box = BubblesFishView.box
            let stretch = shape.stretch
            let k = min(geo.size.width / (box.width * stretch.width),
                        geo.size.height / (box.height * stretch.height)) * 0.74 * canvasZoom
            let fishSize = CGSize(width: box.width * k, height: box.height * k)
            let toFish = { (p: CGPoint) in CGPoint(x: p.x / k + box.minX, y: p.y / k + box.minY) }

            ZStack {
                // 1. Colours and the outline (tap a part with Fill).
                TimelineView(.animation) { timeline in
                    BubblesFishView(paint: paint, outlineDone: outlineDone, ownOutline: ownOutline,
                                    mood: faceMood, scale: k,
                                    lookAt: lookAt, blink: Self.isBlinking(at: timeline.date),
                                    splash: activeSplash?.frame(at: timeline.date))
                }
                .contentShape(FishSilhouette())
                .onTapGesture { location in fillPart(at: toFish(location)) }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { look(at: toFish($0.location)) }
                        .onEnded { _ in lookSoon() }
                )

                // 2. Free painting, kept inside the fish (a little extra room
                //    so lines traced on the dotted outline stay whole).
                PaintCanvas(
                    drawing: $drawing,
                    tool: tool.pencilKitTool(color: colorHex, size: size),
                    zoom: k,
                    onTouch: { point in
                        if let point { look(at: toFish(point)) } else { lookSoon() }
                    },
                    onStroke: { before in
                        record(Snapshot(paint: paint, drawing: before, outlineDone: outlineDone, ownOutline: ownOutline))
                        strokeEnded()
                    }
                )
                .frame(width: fishSize.width, height: fishSize.height)
                .mask(FishSilhouette(padding: BubblesFishView.artPadding))
                .allowsHitTesting(tool != .fill)

                // 3. Only the face goes over the strokes.
                TimelineView(.periodic(from: .now, by: 0.05)) { timeline in
                    BubblesFishView(paint: paint, mood: faceMood, scale: k, layer: .faceOnly,
                                    lookAt: lookAt, blink: Self.isBlinking(at: timeline.date))
                }
                .allowsHitTesting(false)
            }
            .frame(width: fishSize.width, height: fishSize.height)
            .guideTarget("artFishBody")
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let point): look(at: toFish(point))
                case .ended: lookSoon()
                }
            }
            .scaleEffect(x: stretch.width, y: stretch.height)
            .modifier(ReactionAnimation(reaction: reaction))
            .position(x: geo.size.width / 2 + pan.width, y: geo.size.height / 2 + 24 + pan.height)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(fishName) outline to colour")
            .overlay {
                // The hand tool: drag moves the zoomed page instead of painting.
                if moving {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    if panStart == nil { panStart = pan }
                                    let start = panStart ?? .zero
                                    let limitX = geo.size.width * 0.5 * canvasZoom
                                    let limitY = geo.size.height * 0.5 * canvasZoom
                                    pan = CGSize(width: min(limitX, max(-limitX, start.width + value.translation.width)),
                                                 height: min(limitY, max(-limitY, start.height + value.translation.height)))
                                }
                                .onEnded { _ in panStart = nil }
                        )
                }
            }
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { value in
                        if zoomStart == nil { zoomStart = canvasZoom }
                        canvasZoom = min(3, max(1, (zoomStart ?? 1) * value.magnification))
                    }
                    .onEnded { _ in
                        zoomStart = nil
                        if canvasZoom < 1.05 { canvasZoom = 1; moving = false }
                    }
            )
        }
        .overlay(alignment: .bottomTrailing) {
            CanvasControls(zoom: $canvasZoom, maxZoom: 3, moving: $moving)
                .padding(.trailing, 16)
                .padding(.bottom, 100)
        }
        // At the top, next to ✕ (the tools are on the left, the colours along
        // the bottom), so nothing ever covers what Bubbles says.
        .overlay(alignment: .topLeading) {
            if coachStep == nil {
                TalkingBubble(line: currentLine)
                    .frame(maxWidth: 560, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 96)
                    .padding(.top, 14)
                    .allowsHitTesting(false)
            }
        }
        // Bubbles says it out loud too (not over the guide).
        .onChange(of: currentLine.text, initial: true) { _, text in
            guard coachStep == nil, phase == .painting else { return }
            fishVoice.say(text)
        }
        .onDisappear { fishVoice.stop() }
        .overlay(alignment: .bottom) {
            if !outlineDone && !drawing.strokes.isEmpty {
                traceBar
                    .padding(.bottom, 14)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.4), value: outlineDone)
        .animation(.spring(duration: 0.4), value: drawing.strokes.isEmpty)
    }

    /// Only shows once the child starts drawing on the dots: how much is
    /// traced, and (when it's enough) keep your own lines or make them neat.
    private var traceBar: some View {
        let shown = min(1, traced / OutlineTracing.goal)
        return HStack(spacing: 14) {
            Image(systemName: tracingReady ? "checkmark.seal.fill" : "scribble.variable")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(tracingReady ? Theme.leaf : Theme.ink)
            VStack(alignment: .leading, spacing: 4) {
                Text(tracingReady ? "You drew the outline!" : "Tracing the dots: \(Int(shown * 100))%")
                    .font(Theme.font(16, .bold))
                    .contentTransition(.numericText())
                ProgressView(value: shown)
                    .tint(tracingReady ? Theme.leaf : Theme.sunshine)
                    .frame(width: 150)
            }
            if tracingReady {
                Button {
                    finishOutline(keepMine: true)
                    tool = .fill
                } label: { Label("Keep my lines", systemImage: "scribble") }
                    .buttonStyle(.chunky)
                Button {
                    finishOutline(keepMine: false)
                    tool = .fill
                } label: { Label("Make it neat", systemImage: "sparkles") }
                    .buttonStyle(.chunkySecondary)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
        .guideTarget("artTraceBar")
    }

    // MARK: Bubbles feels alive

    /// The fish as painted right now (not saved yet), for the naming step.
    private var previewFish: Fish {
        var preview = fish ?? .newBubbles()
        preview.paint = paint
        preview.strokes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        preview.outlineDone = true
        preview.ownOutline = ownOutline
        return preview
    }

    private var currentLine: StoryLine {
        if let spoken { return spoken }
        if !outlineDone && paint.isBlank && drawing.strokes.isEmpty {
            return StoryLine(text: "Pick a colour and tap me! Or trace my dots first, if you like.", feeling: .worried)
        }
        return AquaArtStory.line(tool: tool, outlineDone: true, traced: traced, tracingReady: tracingReady,
                                 paint: paint, hasStrokes: !drawing.strokes.isEmpty)
    }

    private var faceMood: BubblesFishView.Mood {
        if giggling { return .giggle }
        if paint.isBlank && drawing.strokes.isEmpty && !outlineDone { return .worried }
        return .normal
    }

    private static func isBlinking(at date: Date) -> Bool {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4.2) < 0.18
    }

    private func look(at point: CGPoint) {
        lookResetTask?.cancel()
        lookAt = point
    }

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

    private func strokeEnded() {
        guard tool != .eraser, let lookAt else { return }
        react(to: BubblesFishView.part(at: lookAt))
    }

    // MARK: Actions

    private func fillPart(at point: CGPoint) {
        guard tool == .fill, let part = BubblesFishView.part(at: point) else { return }
        commitSplash()
        record(snapshot)
        react(to: part)
        if reduceMotion {
            paint.colors[part] = colorHex
            return
        }
        activeSplash = ActiveSplash(part: part, color: colorHex, origin: point, start: .now)
        splashTask = Task {
            try? await Task.sleep(for: .seconds(Self.splashDuration))
            if !Task.isCancelled { commitSplash() }
        }
    }

    private func commitSplash() {
        splashTask?.cancel()
        splashTask = nil
        guard let splash = activeSplash else { return }
        paint.colors[splash.part] = splash.color
        activeSplash = nil
    }

    private func cancelSplash() {
        splashTask?.cancel()
        splashTask = nil
        activeSplash = nil
    }

    /// Keep my lines: the child's tracing IS the outline. Make it neat: their
    /// tracing snaps into the clean outline. (Undo brings back what was there.)
    private func finishOutline(keepMine: Bool) {
        guard !outlineDone else { return }
        record(snapshot)
        if !keepMine { drawing = OutlineTracing.removingTracingStrokes(from: drawing) }
        ownOutline = keepMine
        outlineDone = true
    }

    /// Remembers how it was before a change (for Undo); a new change clears Redo.
    private func record(_ before: Snapshot) {
        history.append(before)
        future.removeAll()
    }

    private func redo() {
        cancelSplash()
        guard let next = future.popLast() else { return }
        history.append(snapshot)
        paint = next.paint
        drawing = next.drawing
        outlineDone = next.outlineDone
        ownOutline = next.ownOutline
    }

    private func undo() {
        cancelSplash()
        guard let last = history.popLast() else { return }
        future.append(snapshot)
        paint = last.paint
        drawing = last.drawing
        outlineDone = last.outlineDone
        ownOutline = last.ownOutline
        say(AquaArtStory.undo)
    }

    private func startAgain() {
        cancelSplash()
        record(snapshot)
        paint = FishPaint()
        drawing = ownOutline ? OutlineTracing.tracingStrokes(in: drawing) : PKDrawing()
    }

    private func load() {
        guard let fish else { return }
        paint = fish.paint
        outlineDone = fish.hasOutline
        ownOutline = fish.ownOutline ?? false
        drawing = fish.strokes.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
        traced = OutlineTracing.tracedFraction(of: drawing)
        // Tracing comes first, so start with a brush; once the outline is there, Fill.
        // (The first time, the guide starts on Fill so the child picks the Brush themself.)
        // The guide shows the first time, and always while colouring white
        // Bubbles in the story (onboarding can be played again).
        coachOn = !ArtCoach.seen(ArtCoach.colourKey) || (fish.kind == .bubbles && paint.isBlank && !outlineDone)
        tool = outlineDone || coachOn ? .fill : .brush
        if isNew {
            say(StoryLine(text: "Hi, I'm \(fishName)! Give me colours!", feeling: .excited))
        }
    }

    /// Saves the colours (so going back to the painting keeps them).
    private func saveColours() {
        commitSplash()
        // The fish always swims with an outline: their own lines if they traced it.
        finishOutline(keepMine: tracingReady)
        let strokes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        earned += game.paintFish(fishID, paint: paint, strokes: strokes, outlineDone: true, ownOutline: ownOutline)
    }

    private func goToNaming() {
        saveColours()
        // Bubbles is always Bubbles: after his ✓ he comes alive and swims
        // straight away (no "Here's Bubbles!" screen). Other fish get named.
        if fish?.kind == .bubbles {
            letItSwim()
            return
        }
        withAnimation(.spring(duration: 0.4)) { phase = .naming }
    }

    private func letItSwim() {
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.7)) { phase = .releasing }
        } else {
            withAnimation(.easeInOut(duration: 0.3)) { phase = .comingAlive }
        }
    }

    /// Back to the hub. Colours are kept; a new fish nobody coloured leaves again.
    private func back() {
        commitSplash()
        if hasPainted {
            let strokes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
            _ = game.paintFish(fishID, paint: paint, strokes: strokes, outlineDone: outlineDone, ownOutline: ownOutline)
        } else if isNew {
            game.removeFish(fishID)
        }
        onBack()
    }
}

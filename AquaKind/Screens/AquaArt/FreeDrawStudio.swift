import PencilKit
import SwiftUI

/// Create: a blank sheet of paper. Draw with the brush or crayon, pour
/// colour into closed shapes with the bucket, or start from a ready outline.
/// Tap the big ✓ and whatever was drawn is cut out exactly as drawn, then
/// "You made a fish!" (name, turn it round, eyes) → into the tank.
/// A plant grows from the sand and sways; a decoration stands on the sand.
struct FreeDrawStudio: View {
    let category: ArtCategory
    /// Drawing an existing fish again (nil = a new one).
    var fishID: Fish.ID? = nil
    /// Drawing an existing plant or decoration again (nil = a new one).
    var artID: TankArt.ID? = nil
    /// Discover & Build: the real thing being made (its pill at the top, its piece first).
    var discovery: Discovery? = nil
    var onBack: () -> Void
    /// A drawn fish jumped into the tank (with the stars earned).
    var onFish: (Fish.ID, Int) -> Void
    /// A drawn plant or decoration was put in the tank (with the stars earned).
    var onPlaced: (Int) -> Void

    @Environment(GameState.self) private var game

    /// Each change, so Undo can take it back.
    private enum Edit {
        case lines(before: PKDrawing)
        case fill
        case clear(drawing: PKDrawing, fills: [FillLayer.Op], base: CGImage?)
    }

    @State private var drawing = PKDrawing()
    @State private var edits: [Edit] = []
    @State private var tool: ArtTool = .brush
    @State private var size: BrushSize = .medium
    @State private var colorHex: UInt32 = 0x1F1F24
    @State private var fills = FillLayer()
    /// Bumped when the fills change (the layer itself isn't observed).
    @State private var fillVersion = 0
    @State private var canvasSize = CGSize.zero
    @State private var pouring = false
    @State private var building = false
    @State private var showOutlines = false
    /// The outline under the page: dotted guide lines to draw over or around.
    /// It's only a guide: it never becomes part of the picture.
    @State private var guide: StarterOutline?
    /// The page's zoom and scroll (PencilKit zooms the lines itself; the
    /// fills and the guide follow it).
    @State private var drawZoom: CGFloat = 1
    @State private var viewZoom: CGFloat = 1
    @State private var viewOffset: CGPoint = .zero
    @State private var note: String?
    @State private var noteTask: Task<Void, Never>?

    /// The cut-out, once ✓ is tapped: shows "You made a …!".
    @State private var made: MadeCreation?

    /// 💡 The theme's idea dice (docs/Theme_Christmas.md §8): the page opens
    /// blank, an idea comes only when asked for.
    @State private var idea: ThemeIdea?
    @State private var showIdea = false
    @State private var ideaWiggles = 0
    @State private var ideaVoice = ThemeNarrator()
    /// 🌀 The last squiggle: the page before it, and the strokes right after,
    /// so tapping again straight away swaps it for a new one.
    @State private var squiggleBefore: PKDrawing?
    @State private var squiggleStrokes: Int?

    /// Size (move) tool: the shape picked up (a stroke's index), the page as
    /// it was when the finger went down (for Undo, and to move from), and how
    /// far it has been dragged and pinched so far.
    @State private var moving: Int?
    @State private var moveBefore: PKDrawing?
    @State private var moveCentre: CGPoint = .zero
    @State private var moveDrag: CGSize = .zero
    @State private var movePinch: CGFloat = 1
    @State private var moveDragging = false
    @State private var movePinching = false

    /// The theme aquarium's creative guidance (nil in My Tank and older themes).
    private var creative: ThemeCreative? { game.activeTheme?.creative }

    /// First time here: the guide shows how (see ArtGuide.swift).
    @State private var coachOn = false
    @State private var coachDone: Set<String> = []

    /// The fish being edited (it keeps its name and face).
    private var editedFish: Fish? { fishID.flatMap { id in game.data.fish.first { $0.id == id } } }

    private var hasArt: Bool { !drawing.strokes.isEmpty || !fills.isEmpty }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                page
                popUps
            if made != nil {
                MadeItView(category: category,
                           creation: Binding(get: { made! }, set: { made = $0 }),
                           startName: editedFish?.name ?? artID.flatMap { id in game.data.art.first { $0.id == id }?.name },
                           startFace: editedFish?.face ?? artID.flatMap { id in game.data.art.first { $0.id == id }?.face },
                           startRow: artID.flatMap { id in game.data.art.first { $0.id == id }?.row },
                           startSize: editedFish?.size ?? artID.flatMap { id in game.data.art.first { $0.id == id }?.place?.scale },
                           onBack: { withAnimation(.spring(duration: 0.4)) { made = nil } },
                           onDone: finish)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
            }
            // Pinned to the screen (see StudioScaffold).
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .artCoach(coachStep, onFinished: { coachDone.insert($0) })
        .onAppear {
            load()
            coachOn = !ArtCoach.drawingSeen
        }
        .onChange(of: colorHex) { _, _ in
            if hasArt { coachDone.insert("moreColours") }
        }
        // Stuck on a blank page for a while: 💡 wiggles once (no voice, no pop-up).
        .task {
            guard creative != nil else { return }
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled, !hasArt, idea == nil, !showIdea { ideaWiggles += 1 }
        }
        .onDisappear { ideaVoice.stop() }
    }

    // MARK: The page

    private var page: some View {
        StudioScaffold(
            title: category.drawTitle,
            onBack: back,
            tools: ArtTool.freeDrawing, tool: $tool, size: $size, colorHex: $colorHex,
            canUndo: !edits.isEmpty, canClear: hasArt,
            onUndo: undo, onClear: clear,
            onToolTap: { t in if t != .eraser { coachDone.insert("pickBrush") } },
            nextTitle: "Bring it to life", nextIcon: "checkmark",
            canGoNext: hasArt && !building && !pouring,
            onNext: { Task { await build() } },
            extras: AnyView(VStack(spacing: 12) {
                outlineButton
                if creative != nil {
                    ThemeIdeaButton(wiggles: ideaWiggles) { rollIdea() }
                    SquiggleButton { addSquiggle() }
                }
            }),
            zoom: $drawZoom,
            remembersTool: true
        ) {
            ZStack {
                let _ = fillVersion
                // Under the lines, moving and zooming with the page: the fills, then the guide.
                ZStack(alignment: .topLeading) {
                    if let image = fills.image {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .interpolation(.medium)
                            .frame(width: CGFloat(fills.width), height: CGFloat(fills.height))
                    }
                    if let guide, canvasSize.width > 10 {
                        guide.guidePath(in: canvasSize)
                            .stroke(Color(hex: 0x8A97A8), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round,
                                                                            dash: [2, 9]))
                            .frame(width: canvasSize.width, height: canvasSize.height)
                    }
                }
                .scaleEffect(viewZoom, anchor: .topLeading)
                .offset(x: -viewOffset.x, y: -viewOffset.y)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .allowsHitTesting(false)

                PaintCanvas(drawing: $drawing, tool: tool.pencilKitTool(color: colorHex, size: size, scale: 1.6),
                            pinchZoom: $drawZoom,
                            drawingEnabled: tool.draws && !building,
                            // The bucket: tap inside a shape (it works zoomed in, too).
                            onTap: tool == .fill ? { point in Task { await pour(at: point) } } : nil,
                            onViewport: { zoom, offset in
                                viewZoom = zoom
                                viewOffset = offset
                            }) { before in
                    edits.append(.lines(before: before))
                }
                .allowsHitTesting(!building)
                // Size: pick up a shape you drew, drag it, pinch it bigger or smaller.
                if tool == .move && !building {
                    shapeMover
                }
                if building || pouring {
                    ProgressView().controlSize(.large).tint(Theme.ink)
                }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { new in
                canvasSize = new
                fills.fit(width: Int(new.width), height: Int(new.height))
                fillVersion += 1
            }
        }
    }

    /// Notes and the outline tray sit above everything (even the palettes).
    @ViewBuilder
    private var popUps: some View {
        ZStack {
            if let note {
                Text(note)
                    .font(Theme.font(20, .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Theme.lemon))
                    .overlay(Capsule().strokeBorder(.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 3)
                    // (Padding inside the frame: outside, it made the page taller than
                    // the screen and pushed ✕, ✓ and the palettes off the edges.)
                    .padding(.top, 120)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
            if showOutlines {
                outlineTray
                    .padding(.leading, 84)
                    .padding(.top, 74)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .transition(.scale(scale: 0.8, anchor: .topLeading).combined(with: .opacity))
            }
            // Discover & Build: what's being made, small at the top. Tap it to hear the fact again.
            if let discovery, idea == nil, !showIdea {
                ThemeIdeaPill(text: "\(discovery.picture)  \(discovery.yourOwn)") {
                    ideaVoice.say("\(discovery.fact) \(discovery.question)")
                }
                .padding(.top, 104)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            // The idea, small at the top, after ✓ OK.
            if let idea, !showIdea {
                ThemeIdeaPill(text: ThemeIdeaCard.capitalised(idea.text(for: category))) { showIdea = true }
                    .padding(.top, 104)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if showIdea, let idea {
                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture { closeIdea() }
                ThemeIdeaCard(idea: idea, category: category,
                              onSpeak: { speak(idea) },
                              onAgain: rollIdea,
                              onOK: closeIdea)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: note)
        .animation(.spring(duration: 0.35), value: showOutlines)
        .animation(.spring(duration: 0.35), value: showIdea)
    }

    // MARK: 💡 The idea dice

    /// Rolls a new idea (never the same twice in a row) and reads it aloud.
    private func rollIdea() {
        // Making a thing the child chose (Discover & Build): that thing stays,
        // only the twist rolls ("a starfish that's sleepy").
        let keep = discovery.map { ThemeCreative.Thing(word: $0.name, picture: $0.picture) }
        guard let creative, let next = ThemeIdea.roll(from: creative, not: idea, keep: keep) else { return }
        showOutlines = false
        idea = next
        showIdea = true
        SoundPlayer.shared.play(.bubble, volume: 0.6)
        speak(next)
    }

    private func speak(_ idea: ThemeIdea) {
        ideaVoice.say("\(ThemeIdeaCard.capitalised(idea.text(for: category)))! \(idea.twist.question)")
    }

    private func closeIdea() {
        ideaVoice.stop()
        showIdea = false
    }

    // MARK: Size: move a shape, or make it bigger or smaller

    /// A clear layer over the page while Size is picked: touch a shape to pick
    /// it up (a dotted box shows round it), drag to move it, pinch with two
    /// fingers to make it bigger or smaller. Undo puts it back.
    private var shapeMover: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle())
            if let i = moving, drawing.strokes.indices.contains(i) {
                let r = drawing.strokes[i].renderBounds
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color(hex: 0x8E6CF0), style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .frame(width: r.width * viewZoom + 20, height: r.height * viewZoom + 20)
                    .offset(x: r.minX * viewZoom - viewOffset.x - 10, y: r.minY * viewZoom - viewOffset.y - 10)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if !moveDragging {
                        moveDragging = true
                        // A new touch picks up whatever shape is under the finger.
                        if !movePinching { pickShape(at: toDrawing(v.startLocation)) }
                    }
                    moveDrag = CGSize(width: v.translation.width / max(0.01, viewZoom),
                                      height: v.translation.height / max(0.01, viewZoom))
                    applyMove()
                }
                .onEnded { _ in
                    moveDragging = false
                    finishMove()
                }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { v in
                    movePinching = true
                    if moveBefore == nil { startMove() }
                    movePinch = min(4, max(0.2, v.magnification))
                    applyMove()
                }
                .onEnded { _ in
                    movePinching = false
                    finishMove()
                }
        )
        // Picked again later: nothing is held yet (the strokes may have changed since).
        .onAppear { moving = nil }
        .accessibilityLabel("Touch a shape to pick it up. Drag to move it, pinch to make it bigger or smaller.")
    }

    /// A point on the screen, in the drawing's own coordinates (the page may be zoomed and scrolled).
    private func toDrawing(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x + viewOffset.x) / max(0.01, viewZoom), y: (p.y + viewOffset.y) / max(0.01, viewZoom))
    }

    /// The shape under the finger: the newest one drawn there (a closed shape
    /// counts from anywhere inside it, so a circle is easy to pick up).
    private func pickShape(at p: CGPoint) {
        let strokes = drawing.strokes
        moving = strokes.indices.reversed().first { strokes[$0].renderBounds.insetBy(dx: -16, dy: -16).contains(p) }
        if moving != nil {
            startMove()
            SoundPlayer.shared.play(.bubble, volume: 0.35)
        } else {
            moveBefore = nil
        }
    }

    private func startMove() {
        guard let i = moving, drawing.strokes.indices.contains(i) else { return }
        moveBefore = drawing
        let r = drawing.strokes[i].renderBounds
        moveCentre = CGPoint(x: r.midX, y: r.midY)
        moveDrag = .zero
        movePinch = 1
    }

    /// The picked-up shape, moved and resized round its middle.
    private func applyMove() {
        guard let i = moving, let before = moveBefore, before.strokes.indices.contains(i) else { return }
        var strokes = before.strokes
        var stroke = strokes[i]
        stroke.transform = stroke.transform
            .concatenating(CGAffineTransform(translationX: -moveCentre.x, y: -moveCentre.y))
            .concatenating(CGAffineTransform(scaleX: movePinch, y: movePinch))
            .concatenating(CGAffineTransform(translationX: moveCentre.x + moveDrag.width, y: moveCentre.y + moveDrag.height))
        strokes[i] = stroke
        drawing = PKDrawing(strokes: strokes)
    }

    /// Both fingers are off: keep it, and let Undo put it back.
    private func finishMove() {
        guard !moveDragging, !movePinching else { return }
        if let before = moveBefore, before != drawing {
            edits.append(.lines(before: before))
        }
        moveBefore = nil
        moveDrag = .zero
        movePinch = 1
    }

    // MARK: 🌀 Squiggle start

    /// One random squiggle in the theme's colours, as a real line: keep it,
    /// draw round it, erase it or Undo it. Tapped again straight away (nothing
    /// drawn since), it's swapped for a new one.
    private func addSquiggle() {
        guard let creative, canvasSize.width > 10 else { return }
        showOutlines = false
        var before = drawing
        if let old = squiggleBefore, squiggleStrokes == drawing.strokes.count, !edits.isEmpty {
            edits.removeLast()
            before = old
        }
        let colours = creative.squiggleColours.isEmpty ? [colorHex] : creative.squiggleColours
        var next = before
        next.strokes.append(contentsOf: PathStrokes.strokes(from: Squiggle.random(in: canvasSize),
                                                            color: UIColor(hex: colours.randomElement() ?? colorHex),
                                                            width: 8))
        let first = squiggleBefore == nil
        drawing = next
        edits.append(.lines(before: before))
        squiggleBefore = before
        squiggleStrokes = next.strokes.count
        if tool == .fill || tool == .eraser || tool == .move { tool = .pencil }
        SoundPlayer.shared.play(.whoosh, volume: 0.4)
        ideaVoice.say(first ? "What could this become? Turn it into anything!" : "What could this one become?")
    }

    // MARK: Start from an outline

    /// "Start from an outline": a fish (or leaf, or house) in dotted lines.
    private var outlineButton: some View {
        Button {
            showOutlines.toggle()
            coachDone.insert("outline")
        } label: {
            ZStack {
                Circle().fill(.white)
                Circle().strokeBorder(Theme.sunshine, lineWidth: showOutlines ? 4 : 0)
                Image(systemName: category == .fish ? "fish" : category == .plant ? "leaf" : "house")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(Color(hex: 0x8A97A8))
                Circle()
                    .strokeBorder(Color(hex: 0x8A97A8), style: StrokeStyle(lineWidth: 2.5, dash: [3, 5]))
                    .padding(6)
            }
            .frame(width: 54, height: 54)
            .shadow(color: .black.opacity(0.18), radius: 5, y: 3)
        }
        .buttonStyle(SquishStyle())
        .accessibilityLabel("Start from an outline")
        .guideTarget("artOutline")
    }

    private var outlineTray: some View {
        // A theme with creative guidance offers starter pieces (a star, a bell…)
        // to build on, never finished outlines (docs/Theme_Christmas.md §8.4).
        var outlines = creative.map { $0.pieces.map { StarterOutline.piece($0) } } ?? StarterOutline.all(for: category)
        // The thing being made: its own starter piece comes first.
        if let piece = discovery?.piece {
            outlines.removeAll { $0 == .piece(piece) }
            outlines.insert(.piece(piece), at: 0)
        }
        return VStack(spacing: 0) {
        // What to do with it, in one line on the tray itself.
        Text("Pick one, then draw over its dots, or add your own ideas!")
            .font(Theme.font(16, .heavy))
            .foregroundStyle(Theme.ink.opacity(0.75))
            .padding(.top, 12)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                if guide != nil {
                    Button {
                        guide = nil
                        showOutlines = false
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 40)).foregroundStyle(Color(hex: 0x8A97A8))
                                .frame(width: 92, height: 80)
                            Text("No outline").font(Theme.font(13, .heavy)).foregroundStyle(Theme.ink.opacity(0.7))
                        }
                        .frame(width: 108, height: 112)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0xF1F4F8)))
                    }
                    .buttonStyle(SquishStyle())
                }
                ForEach(outlines) { outline in
                    Button { useOutline(outline) } label: {
                        VStack(spacing: 4) {
                            outline.thumbnail
                                .frame(width: 92, height: 80)
                                .clipped()
                            Text(outline.title)
                                .font(Theme.font(13, .heavy))
                                .foregroundStyle(Theme.ink.opacity(0.7))
                                .lineLimit(1)
                        }
                        .frame(width: 108, height: 112)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0xEAF6FF)))
                    }
                    .buttonStyle(SquishStyle())
                    .accessibilityLabel("Start from a \(outline.title.lowercased())")
                }
            }
            .padding(12)
        }
        }
        .frame(maxWidth: 620)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Color(hex: 0xBFE3FF), lineWidth: 3))
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
    }

    /// The outline goes under the page as dotted guide lines: draw over them,
    /// around them, or tap inside with the bucket. Only what the child
    /// draws and fills becomes the picture.
    private func useOutline(_ outline: StarterOutline) {
        guard canvasSize.width > 10 else { return }
        guide = outline
        showOutlines = false
        if tool == .fill || tool == .eraser || tool == .move { tool = .pencil }
        if case .piece = outline {
            say("Build on it: add fins, a tail, a face… anything!")
        } else {
            say("Draw over the dotted lines, or make your own around them!")
        }
    }

    // MARK: The guide (first time only)

    private var coachStep: ArtCoachStep? {
        guard coachOn, made == nil else { return nil }
        if !coachDone.contains("tools") { return ArtCoach.tools(ArtTool.freeDrawing) }
        if !coachDone.contains("pickBrush") { return ArtCoach.pickDrawBrush }
        // Before the first line: there are outlines to start from.
        if !hasArt && guide == nil && !coachDone.contains("outline") { return ArtCoach.outlineIdea }
        if !hasArt { return ArtCoach.drawAnything(category) }
        if !coachDone.contains("moreColours") { return ArtCoach.moreColours }
        if !coachDone.contains("bringToLife") { return ArtCoach.bringToLife }
        return nil
    }

    // MARK: Actions

    private func say(_ text: String) {
        note = text
        noteTask?.cancel()
        noteTask = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { note = nil }
        }
    }

    /// The bucket: fill the closed shape under the finger.
    private func pour(at point: CGPoint) async {
        // The dotted guide counts as walls for the bucket, so its parts can be filled straight away.
        var walls = drawing
        if let guide { walls.strokes.append(contentsOf: guide.strokes(in: canvasSize)) }
        guard !pouring, let lines = PageCapture.lineAlpha(of: walls, size: canvasSize) else { return }
        let w = fills.width, h = fills.height
        guard lines.count == w * h else { return }
        pouring = true
        let seed = (x: Int(point.x), y: Int(point.y))
        let colour = colorHex
        let mask = await Task.detached(priority: .userInitiated) {
            FloodFill.region(lines: lines, width: w, height: h, seed: seed)
        }.value
        pouring = false
        guard let mask else {
            say(drawing.strokes.isEmpty ? "Draw a shape first, then tap inside it!"
                                        : "Close up the shape, then tap inside it!")
            return
        }
        fills.add(mask: mask, color: colour)
        edits.append(.fill)
        fillVersion += 1
        coachDone.insert("moreColours")
    }

    private func undo() {
        guard let last = edits.popLast() else { return }
        switch last {
        case .lines(let before):
            drawing = before
        case .fill:
            fills.removeLast()
        case .clear(let oldDrawing, let oldFills, let oldBase):
            drawing = oldDrawing
            fills.setBase(oldBase)
            fills.replace(with: oldFills)
        }
        fillVersion += 1
    }

    private func clear() {
        edits.append(.clear(drawing: drawing, fills: fills.ops, base: fills.base))
        drawing = PKDrawing()
        fills.setBase(nil)
        guide = nil
        fills.replace(with: [])
        fillVersion += 1
    }

    /// Opening something made before, to edit it: its lines and its colours.
    private func load() {
        var savedFills: Data?
        if let fishID, let fish = game.data.fish.first(where: { $0.id == fishID }) {
            drawing = fish.drawing.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
            savedFills = fish.fills
        } else if let artID, let item = game.data.art.first(where: { $0.id == artID }) {
            drawing = item.drawing.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
            savedFills = item.fills
        }
        if let savedFills, let image = UIImage(data: savedFills)?.cgImage {
            fills.setBase(image)
            fillVersion += 1
        }
    }

    /// Drawing + fills → a clean cut-out (off the main thread) → "You made a …!".
    private func build() async {
        coachDone.insert("bringToLife")
        guard let snapshot = PageCapture.snapshot(of: drawing, fills: fills, canvas: canvasSize) else {
            say("Draw something first!")
            return
        }
        building = true
        let cutout = await Task.detached(priority: .userInitiated) {
            CreatureCutout.make(from: snapshot, nose: nil)
        }.value
        building = false
        guard let cutout, let png = cutout.pngData else {
            say("Hmm, I can't find its shape. Try drawing it bigger?")
            return
        }
        if coachOn {
            ArtCoach.markSeen(ArtCoach.drawKey(category))
            coachOn = false
        }
        withAnimation(.spring(duration: 0.45)) { made = MadeCreation(cutout: cutout, png: png) }
    }

    /// "Let it swim!" / "Put it in my tank!".
    private func finish(name: String, face: FishFace?, row: TankRow, size: Double) {
        guard let made else { return }
        let strokes = drawing.dataRepresentation()
        if category == .fish {
            let isNew = fishID == nil
            guard let id = fishID ?? makeFish(named: name) else {
                withAnimation { self.made = nil }
                say("The tank is full! Put a fish away in My Creations to make room.")
                return
            }
            let earned = game.drawFish(id, art: made.png, drawing: strokes)
            game.setFills(id, fills.pngData)
            game.setFace(id, face)
            game.setFishSize(id, size)
            game.renameFish(id, to: name)
            if isNew { game.setPersonality(id, Personality.allCases.randomElement() ?? .playful) }
            onFish(id, earned)
        } else if let artID, var saved = game.data.art.first(where: { $0.id == artID }) {
            // Drawn again: it keeps its spot, unless the child picked another row.
            saved.art = made.png
            saved.aspect = made.aspect
            saved.drawing = strokes
            saved.fills = fills.pngData
            // Its size; it keeps its spot.
            let spot = TankArtLayer.placement(of: saved)
            saved.place = ItemPlace(x: Double(spot.x), y: Double(spot.y), scale: size)
            onPlaced(game.saveArt(saved))
        } else {
            // It starts in its row; on Home the child then holds and drags it
            // wherever they like, and taps ✓.
            var item = TankArt(category: category == .plant ? .plant : .decor, art: made.png, aspect: made.aspect,
                               drawing: strokes, row: row, x: game.freeSpot(in: row))
            item.fills = fills.pngData
            item.place = ItemPlace(x: item.x, y: Double(row.baseY), scale: size)
            onPlaced(game.saveArt(item))
        }
    }

    /// A brand-new drawn fish joins the tank.
    private func makeFish(named name: String) -> Fish.ID? {
        let fish = Fish(name: name, kind: .round, paint: FishPaint())
        guard game.addFish(fish) else { return nil }
        return fish.id
    }

    private func back() {
        if showIdea { closeIdea(); return }
        if showOutlines { showOutlines = false; return }
        onBack()
    }

}

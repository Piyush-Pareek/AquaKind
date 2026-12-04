import PencilKit
import SwiftUI

/// Colour a plant or decoration outline: pick a colour, tap a part, and the
/// colour spreads like ink in water. Or paint on it with a brush, crayon or
/// pencil (the lines stay inside the outline, and go into the tank with it). Plants grow in their own spot; a
/// decoration then asks where it should go.
struct OutlineColourStudio: View {
    enum Target: Equatable {
        case plant(PlantKind)
        /// A decor outline, new (nil) or one already in the tank.
        case decor(DecorOutline, TankArt.ID?)
    }

    let target: Target
    var onBack: () -> Void
    /// A plant was planted (its kind, the Moti earned).
    var onPlanted: (PlantKind, Int) -> Void
    /// A decoration was placed (the Moti earned).
    var onPlaced: (Int) -> Void

    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var paint: [String: UInt32] = [:]
    @State private var drawing = PKDrawing()
    private struct Snap { var paint: [String: UInt32]; var drawing: PKDrawing }
    @State private var history: [Snap] = []
    @State private var future: [Snap] = []
    /// Where an eraser touch started (a tap with the Rubber washes a part's colour off).
    @State private var eraserDown: CGPoint?
    @State private var eraserLast: CGPoint?
    @State private var coachOn = false
    @State private var coachDone: Set<String> = []
    @State private var tool: ArtTool = .fill
    @State private var size: BrushSize = .medium
    @State private var colorHex: UInt32 = 0x5CC46B
    @State private var splash: InkSplash?
    @State private var splashStart = Date.now
    @State private var splashTask: Task<Void, Never>?
    @State private var reaction: Reaction?
    @State private var spoken: StoryLine?
    @State private var sayTask: Task<Void, Never>?
    @State private var placing = false

    private static let splashDuration = 0.55

    private var title: String {
        switch target {
        case .plant(let kind): "Colour a \(kind.title.lowercased())"
        case .decor(let outline, _): "Colour a \(outline.title.lowercased())"
        }
    }

    private var isPlant: Bool {
        if case .plant = target { return true }
        return false
    }

    var body: some View {
        ZStack {
            StudioScaffold(
                title: title,
                step: isPlant ? nil : "1 Colour · 2 Place",
                onBack: onBack,
                tools: ArtTool.fishColouring, tool: $tool, size: $size, colorHex: $colorHex,
                canUndo: !history.isEmpty, canClear: hasPainted,
                onUndo: undo, onClear: clear,
                canRedo: !future.isEmpty, onRedo: redo,
                nextTitle: !hasPainted ? "Colour a part first" : (isPlant ? "Plant it in my tank" : "Next: place it"),
                nextIcon: isPlant ? "leaf.fill" : "arrow.right",
                canGoNext: hasPainted, onNext: next
            ) {
                canvasCard
            }
            if placing, case .decor(let outline, let id) = target {
                PlaceItemView(title: "Where does it go?",
                              suggested: outline.row,
                              preview: { DecorOutlineView(outline: outline, paint: paint, scale: 0.32, strokes: strokesData) },
                              onBack: { withAnimation(.spring(duration: 0.4)) { placing = false } },
                              onPlace: { row in place(outline, id: id, row: row) })
                    .transition(.move(edge: .trailing))
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: paint)
        .artCoach(coachStep) { id in
            coachDone.insert(id)
        }
        .onChange(of: paint.isEmpty) { _, empty in
            if !empty, coachOn {
                ArtCoach.markSeen(ArtCoach.outlineKey)
                coachOn = false
            }
        }
        .onAppear {
            load()
            coachOn = !ArtCoach.seen(ArtCoach.outlineKey)
        }
    }

    private var hasPainted: Bool { !paint.isEmpty || !drawing.strokes.isEmpty }
    private var strokesData: Data? { drawing.strokes.isEmpty ? nil : drawing.dataRepresentation() }

    /// First time: a quick look at the tools, then "pick a colour and tap a part".
    private var coachStep: ArtCoachStep? {
        guard coachOn, !placing else { return nil }
        if !coachDone.contains("tools") { return ArtCoach.tools(ArtTool.fishColouring) }
        if paint.isEmpty && tool == .fill { return ArtCoach.fillOutline }
        if paint.isEmpty { return ArtCoach.pickFill }
        return nil
    }

    // MARK: Canvas

    private var canvasCard: some View {
        GeometryReader { geo in
            let box = canvasBox
            let k = min(geo.size.width / box.width, (geo.size.height - 90) / box.height) * 0.9
            let itemSize = CGSize(width: box.width * k, height: box.height * k)
            let toItem = { (p: CGPoint) in CGPoint(x: p.x / k + box.minX, y: p.y / k + box.minY) }
            ZStack {
                TimelineView(.animation(paused: splash == nil)) { timeline in
                    artwork(scale: k, progress: splashProgress(at: timeline.date))
                }
                .frame(width: itemSize.width, height: itemSize.height)
                .contentShape(Rectangle())
                .onTapGesture { location in tap(at: toItem(location)) }

                // Brush, crayon and pencil (and the Rubber) paint here, kept inside the outline.
                PaintCanvas(
                    drawing: $drawing,
                    tool: tool.pencilKitTool(color: colorHex, size: size),
                    zoom: k,
                    onTouch: { point in eraserTouch(point.map(toItem)) },
                    onStroke: { before in record(Snap(paint: paint, drawing: before)) }
                )
                .frame(width: itemSize.width, height: itemSize.height)
                .mask(OutlineRegion.path(for: target, scale: k))
                .allowsHitTesting(tool != .fill)
            }
            .frame(width: itemSize.width, height: itemSize.height)
            .guideTarget("artFishBody")
            .modifier(ReactionAnimation(reaction: reaction))
            .position(x: geo.size.width / 2, y: geo.size.height - itemSize.height / 2 - 16)
        }
        .overlay(alignment: .topLeading) {
            TalkingBubble(line: spoken ?? helperLine)
                .frame(maxWidth: 460, alignment: .leading)
                .padding(.leading, 26)
                .padding(.top, 22)
                .allowsHitTesting(false)
        }
    }

    private var canvasBox: CGRect {
        isPlant ? PlantView.box : DecorOutlineView.box
    }

    @ViewBuilder
    private func artwork(scale k: CGFloat, progress: Double) -> some View {
        switch target {
        case .plant(let kind):
            PlantView(kind: kind, paint: plantPaintWithoutLines, scale: k,
                      splash: splash.flatMap { s in
                          PlantPart(rawValue: s.part).map { PlantView.Splash(part: $0, color: s.color, origin: s.origin, progress: progress) }
                      })
        case .decor(let outline, _):
            DecorOutlineView(outline: outline, paint: paint, scale: k,
                             splash: splash.map { InkSplash(part: $0.part, color: $0.color, origin: $0.origin, progress: progress) })
        }
    }

    private func splashProgress(at date: Date) -> Double {
        min(1, max(0, date.timeIntervalSince(splashStart) / Self.splashDuration))
    }

    /// The plant's colours and lines, as saved.
    private var plantPaint: PlantPaint {
        var p = plantPaintWithoutLines
        p.strokes = strokesData
        return p
    }

    /// While colouring, the lines live on the canvas on top (not in the picture).
    private var plantPaintWithoutLines: PlantPaint {
        var p = PlantPaint()
        for (key, hex) in paint { if let part = PlantPart(rawValue: key) { p.colors[part] = hex } }
        return p
    }

    private var helperLine: StoryLine {
        switch target {
        case .plant(let kind):
            return AquaArtStory.plantLine(kind: kind, paint: plantPaint, tool: tool)
        case .decor(let outline, _):
            if tool == .eraser { return StoryLine(text: "Tap a part to wash its colour off.", feeling: .happy) }
            if paint.isEmpty {
                return StoryLine(text: "A \(outline.title.lowercased()) for our tank? Pick a colour and tap it!", feeling: .excited)
            }
            if let missing = outline.parts.first(where: { paint[$0] == nil }) {
                return StoryLine(text: "Ooh! Now the \(outline.partTitle(missing))!", feeling: .happy)
            }
            return StoryLine(text: "So pretty! Let's put it in the tank!", feeling: .love)
        }
    }

    // MARK: Actions

    private func part(at point: CGPoint) -> String? {
        switch target {
        case .plant(let kind): PlantShapes.part(at: point, for: kind)?.rawValue
        case .decor(let outline, _): DecorShapes.part(at: point, for: outline)
        }
    }

    private func tap(at point: CGPoint) {
        guard let part = part(at: point) else { return }
        commitSplash()
        if tool == .eraser {
            guard paint[part] != nil else { return }
            record(Snap(paint: paint, drawing: drawing))
            paint[part] = nil
            reaction = Reaction(kind: .shimmy)
            return
        }
        record(Snap(paint: paint, drawing: drawing))
        reaction = Reaction(kind: [Reaction.Kind.wiggle, .hop, .bounce].randomElement() ?? .wiggle)
        if paint[part] == nil, case .plant(let kind) = target, let plantPart = PlantPart(rawValue: part) {
            say(AquaArtStory.plantPartLine(plantPart, kind: kind))
        }
        if reduceMotion {
            paint[part] = colorHex
            return
        }
        splash = InkSplash(part: part, color: colorHex, origin: point, progress: 0)
        splashStart = .now
        splashTask = Task {
            try? await Task.sleep(for: .seconds(Self.splashDuration))
            if !Task.isCancelled { commitSplash() }
        }
    }

    private func commitSplash() {
        splashTask?.cancel()
        splashTask = nil
        guard let splash else { return }
        paint[splash.part] = splash.color
        self.splash = nil
    }

    private func record(_ before: Snap) {
        history.append(before)
        future.removeAll()
    }

    private func undo() {
        splashTask?.cancel()
        splash = nil
        if let last = history.popLast() {
            future.append(Snap(paint: paint, drawing: drawing))
            paint = last.paint
            drawing = last.drawing
            say(AquaArtStory.undo)
        }
    }

    private func redo() {
        commitSplash()
        guard let next = future.popLast() else { return }
        history.append(Snap(paint: paint, drawing: drawing))
        paint = next.paint
        drawing = next.drawing
    }

    private func clear() {
        splashTask?.cancel()
        splash = nil
        record(Snap(paint: paint, drawing: drawing))
        paint = [:]
        drawing = PKDrawing()
    }

    /// The Rubber rubs out lines; a quick tap with it (no rubbing) washes
    /// the colour off the part under the finger, like before.
    private func eraserTouch(_ point: CGPoint?) {
        guard tool == .eraser else { return }
        if let point {
            if eraserDown == nil { eraserDown = point }
            eraserLast = point
        } else {
            if let down = eraserDown, let last = eraserLast, hypot(last.x - down.x, last.y - down.y) < 6 {
                tap(at: down)
            }
            eraserDown = nil
            eraserLast = nil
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

    /// A plant or decoration already in the tank opens with its colours, to recolour it.
    private func load() {
        switch target {
        case .plant(let kind):
            if let saved = game.data.plants.first(where: { $0.kind == kind }) {
                paint = Dictionary(uniqueKeysWithValues: saved.paint.colors.map { ($0.key.rawValue, $0.value) })
                drawing = saved.paint.strokes.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
            }
        case .decor(_, let id):
            if let id, let saved = game.data.art.first(where: { $0.id == id }) {
                paint = saved.paint
                drawing = saved.strokes.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
            }
        }
    }

    private func next() {
        commitSplash()
        switch target {
        case .plant(let kind):
            let earned = game.plant(kind, paint: plantPaint)
            onPlanted(kind, earned)
        case .decor(let outline, let id):
            // Recolouring one that's already in the tank: it keeps its place.
            if let id, var saved = game.data.art.first(where: { $0.id == id }) {
                saved.paint = paint
                saved.strokes = strokesData
                saved.outline = outline
                onPlaced(game.saveArt(saved))
            } else {
                withAnimation(.spring(duration: 0.4)) { placing = true }
            }
        }
    }

    private func place(_ outline: DecorOutline, id: TankArt.ID?, row: TankRow) {
        var item = TankArt(category: .decor, outline: outline, paint: paint, row: row, x: game.freeSpot(in: row))
        item.strokes = strokesData
        onPlaced(game.saveArt(item))
    }
}

/// The shape of the plant or decoration (for keeping brush lines inside it),
/// laid out like `PlantView` / `DecorOutlineView` at the same scale.
/// (A plain `Path` is used as the mask, so nothing here has to leave the main actor.)
private enum OutlineRegion {
    static func path(for target: OutlineColourStudio.Target, scale: CGFloat) -> Path {
        var region = Path()
        let box: CGRect
        switch target {
        case .plant(let kind):
            box = PlantView.box
            region.addPath(PlantShapes.shape(of: .leaves, for: kind))
            region.addPath(PlantShapes.shape(of: .tips, for: kind))
        case .decor(let outline, _):
            box = DecorOutlineView.box
            for part in outline.parts { region.addPath(DecorShapes.shape(of: part, for: outline)) }
        }
        // A little extra so lines along the edge stay whole.
        let edge = region.strokedPath(StrokeStyle(lineWidth: 10, lineJoin: .round))
        region.addPath(edge)
        return region
            .applying(CGAffineTransform(translationX: -box.minX, y: -box.minY))
            .applying(CGAffineTransform(scaleX: scale, y: scale))
    }
}

import SwiftUI

// The sea guide in Aqua Art *shows* what to do instead of asking the child
// to tap through tips: a short line, and a cartoon hand acting it out
// (tapping a tool, tracing the dots, scribbling on the page). Each step
// moves on by itself when the child does the thing, or, for "just look"
// steps, when the guide has finished talking. No Next buttons.
//
// First visit to a studio:
//   Colour a fish:  tools → pick the Brush → trace the dots → keep/neaten
//                   → pick a colour → pick Fill → tap a part → well done
//   Draw your own:  tools → pick a brush → draw anything → more colours
//                   → the green tick

/// One thing the guide shows.
struct ArtCoachStep: Equatable {
    enum Gesture: Equatable {
        case none
        /// Press on the middle of a target.
        case tap(String)
        /// Press on a spot inside a target (0…1 of its width and height).
        case tapAt(String, UnitPoint)
        /// Tap each target in turn.
        case hop([String])
        /// Slide back and forth across a target.
        case swipeAcross(String)
        /// Go round the oval of a target.
        case trace(String)
        /// Scribble inside a target.
        case scribble(String)
        /// Drag from one spot of a target to another.
        case drag(String, from: UnitPoint, to: UnitPoint)
    }

    var id: String
    var text: String
    var gesture: Gesture
    /// Moves on by itself this many seconds after the guide stops talking.
    /// nil: waits for the child to do it.
    var autoNext: Double? = nil
    /// Shows a small Skip (for steps a child may not want, like tracing).
    var canSkip = false
}

enum ArtCoach {
    /// Seen-once keys. They start with "featureIntro." so the Dev panel's
    /// "reset tips" brings them back too.
    static let colourKey = "featureIntro.artCoach.colour"
    /// One key for drawing a fish, a plant or a decoration: the drawing page
    /// works the same for all three, so its guide plays once, not three times.
    static let drawKeyAll = "featureIntro.artCoach.draw"
    static func drawKey(_ category: ArtCategory) -> String { drawKeyAll }
    /// Seen already (also by older versions, which kept one key per kind).
    static var drawingSeen: Bool {
        seen(drawKeyAll) || ArtCategory.allCases.contains { seen("featureIntro.artCoach.draw.\($0.rawValue)") }
    }

    static func seen(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }
    static func markSeen(_ key: String) { UserDefaults.standard.set(true, forKey: key) }

    static func toolTarget(_ tool: ArtTool) -> String { "artTool.\(tool.rawValue)" }

    // MARK: Steps

    static func tools(_ tools: [ArtTool]) -> ArtCoachStep {
        let text: String
        if tools.contains(.brush) && tools.contains(.fill) {
            text = "These are your tools! Brush and Crayon draw, the bucket pours paint into a shape, and Rubber rubs out."
        } else if tools.contains(.fill) {
            text = "These are your tools! Fill pours paint in, and Rubber washes it off."
        } else {
            text = "These are your tools! Brushes and crayons to draw, and the Rubber to rub out."
        }
        return ArtCoachStep(id: "tools", text: text, gesture: .hop(tools.map(toolTarget)), autoNext: 0.6)
    }

    static let pickBrushToTrace = ArtCoachStep(
        id: "pickBrush", text: "Tap the Brush first!", gesture: .tap(toolTarget(.brush)))

    static let trace = ArtCoachStep(
        id: "trace", text: "Now trace the dots round the fish with your finger!",
        gesture: .trace("artFishBody"), canSkip: true)

    static let keepLines = ArtCoachStep(
        id: "keepLines", text: "Great tracing! Keep your own lines, or make them neat.",
        gesture: .tap("artTraceBar"))

    static let pickColour = ArtCoachStep(
        id: "pickColour", text: "Pick a colour you love!", gesture: .swipeAcross("artPalette"))

    static let pickFill = ArtCoachStep(
        id: "pickFill", text: "Now tap Fill, the paint drop.", gesture: .tap(toolTarget(.fill)))

    /// After the outline: one friendly line, then the guide steps aside
    /// (no nagging about Fill if the child is happily using a crayon).
    static let colourIt = ArtCoachStep(
        id: "colourIt", text: "Now colour it in your way! Fill pours paint into a part, or keep going with your crayon.",
        gesture: .tap(toolTarget(.fill)), autoNext: 1.5)

    // Drawing your own

    static let pickDrawBrush = ArtCoachStep(
        id: "pickBrush", text: "Pick a brush you like!",
        gesture: .hop([toolTarget(.brush), toolTarget(.crayon)]))

    static func drawAnything(_ category: ArtCategory) -> ArtCoachStep {
        let text = switch category {
        case .fish: "Draw anything you like! A fish, a shark, a crab, a monster… anything!"
        case .plant: "Draw any plant you like! Tall, curly, spiky… anything!"
        case .decor: "Draw anything for your tank! A castle, a ship, a treasure chest…"
        }
        return ArtCoachStep(id: "draw", text: text, gesture: .scribble("artFish"))
    }

    /// The outline button: something to start from, for a child who doesn't
    /// know what to draw.
    static let outlineIdea = ArtCoachStep(
        id: "outline", text: "Not sure what to draw? Tap here and pick a dotted outline to start from!",
        gesture: .tap("artOutline"), autoNext: 2.5)

    static let moreColours = ArtCoachStep(
        id: "moreColours", text: "Try lots of colours! Slide along and pick one.",
        gesture: .swipeAcross("artPalette"), autoNext: 3)

    static let bringToLife = ArtCoachStep(
        id: "bringToLife", text: "When it's ready, tap the big green tick!",
        gesture: .tap("artNext"), autoNext: 2)

    static let face = ArtCoachStep(
        id: "face", text: "I gave it real eyes and a smile! Drag them where you like.",
        gesture: .drag("artFaceEye", from: UnitPoint(x: 0.5, y: 0.5), to: UnitPoint(x: -1.2, y: 0.3)),
        autoNext: 1.5)

    // Colouring a plant or decoration outline

}

/// Draws the current step over a studio: the guide (small, top left of the
/// page) and the acting hand. Only the Skip button takes touches.
struct ArtCoachOverlay: View {
    var step: ArtCoachStep
    /// Screen frames of the guide targets (in this view's space).
    var targets: [String: CGRect]
    /// A timed step has finished, or the child tapped Skip.
    var onFinished: (String) -> Void

    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    @State private var talkingUntil = Date.now

    private var guide: GuideKind { GuideKind(rawValue: guideRaw) ?? .turtle }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    Color.clear
                    highlight(time: t)
                    if let motion {
                        GestureHand(motion: motion, time: t)
                    }
                    speaker(time: t, talking: timeline.date < talkingUntil, atTop: speakerAtTop(height: geo.size.height))
                }
            }
        }
        .task(id: step.id) { await run() }
        .onDisappear { GuideVoice.shared.stop() }
    }

    /// The guide sits at the top, next to ✕ (the tools stand on the left and
    /// the colours lie along the bottom, so the top is free). Only when the
    /// thing being shown is up there does it move down to the bottom.
    private func speakerAtTop(height: CGFloat) -> Bool {
        let names: [String] = switch step.gesture {
        case .none: []
        case .tap(let n), .tapAt(let n, _), .swipeAcross(let n), .trace(let n), .scribble(let n), .drag(let n, _, _): [n]
        case .hop(let ns): ns
        }
        // The whole page (drawing anywhere) doesn't count: only small targets.
        let rects = names.filter { $0 != "artFish" }.compactMap { targets[$0] }
        let zone = CGRect(x: 0, y: 0, width: 760, height: 210)
        return !rects.contains { $0.intersects(zone) }
    }

    private func speaker(time t: Double, talking: Bool, atTop: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GuideSpeaker(kind: guide, text: step.text, time: t, talking: talking, size: 92, fontSize: 19)
                .allowsHitTesting(false)
            if step.canSkip {
                Button("Skip") { onFinished(step.id) }
                    .font(Theme.font(15, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(Capsule().fill(Theme.cream))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                    .buttonStyle(.plain)
                    .padding(.leading, 98)
            }
        }
        .frame(width: 600, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: atTop ? .topLeading : .bottomLeading)
        .padding(.leading, atTop ? 96 : 24)
        .padding(.top, atTop ? 14 : 0)
        .padding(.bottom, atTop ? 0 : 110)
        .animation(.spring(duration: 0.35), value: step.id)
        .animation(.spring(duration: 0.35), value: atTop)
    }

    /// A soft yellow ring round what to tap.
    @ViewBuilder
    private func highlight(time t: Double) -> some View {
        let names: [String] = switch step.gesture {
        case .tap(let name): [name]
        default: []
        }
        ForEach(names, id: \.self) { name in
            if let r = targets[name] {
                let pulse = 0.5 + 0.5 * sin(t * 4)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.sunshine, lineWidth: 4 + 2 * pulse)
                    .frame(width: r.width + 14, height: r.height + 14)
                    .position(x: r.midX, y: r.midY)
                    .opacity(0.6 + 0.4 * pulse)
                    .allowsHitTesting(false)
            }
        }
    }

    private var motion: GestureHand.Motion? {
        func point(_ r: CGRect, _ u: UnitPoint) -> CGPoint {
            CGPoint(x: r.minX + r.width * u.x, y: r.minY + r.height * u.y)
        }
        switch step.gesture {
        case .none:
            return nil
        case .tap(let name):
            return targets[name].map { .tap(CGPoint(x: $0.midX, y: $0.midY)) }
        case .tapAt(let name, let u):
            return targets[name].map { .tap(point($0, u)) }
        case .hop(let names):
            let points = names.compactMap { targets[$0] }.map { CGPoint(x: $0.midX, y: $0.midY) }
            return points.isEmpty ? nil : .hop(points)
        case .swipeAcross(let name):
            return targets[name].map {
                .swipe(from: CGPoint(x: $0.minX + $0.width * 0.1, y: $0.midY),
                       to: CGPoint(x: $0.maxX - $0.width * 0.1, y: $0.midY))
            }
        case .trace(let name):
            return targets[name].map { .trace($0.insetBy(dx: $0.width * 0.04, dy: $0.height * 0.08)) }
        case .scribble(let name):
            return targets[name].map { .scribble($0.insetBy(dx: $0.width * 0.22, dy: $0.height * 0.22)) }
        case .drag(let name, let from, let to):
            return targets[name].map { .drag(from: point($0, from), to: point($0, to)) }
        }
    }

    /// Says the line; a timed step then finishes by itself.
    private func run() async {
        let mode = GuideVoiceMode(rawValue: voiceRaw) ?? .recorded
        let duration = GuideVoice.shared.say(GuideLine(id: "artCoach_\(step.id)", text: step.text), guide: guide, mode: mode)
        let talk = mode == .bubbles ? 1.2 + Double(step.text.split(separator: " ").count) * 0.3 : max(0.5, duration - 0.3)
        talkingUntil = .now.addingTimeInterval(mode == .bubbles ? 1.2 : talk)
        guard let linger = step.autoNext else { return }
        try? await Task.sleep(for: .seconds(talk + linger))
        if !Task.isCancelled { onFinished(step.id) }
    }
}

extension View {
    /// Puts the Aqua Art guide over a studio while there's a step to show.
    func artCoach(_ step: ArtCoachStep?, onFinished: @escaping (String) -> Void) -> some View {
        overlayPreferenceValue(GuideTargetKey.self) { anchors in
            if let step {
                GeometryReader { proxy in
                    ArtCoachOverlay(step: step, targets: anchors.mapValues { proxy[$0] }, onFinished: onFinished)
                }
                .transition(.opacity)
            }
        }
    }
}

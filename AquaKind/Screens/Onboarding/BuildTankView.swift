import SwiftUI

/// Onboarding 3: "Build Bubbles a home", all on one screen.
/// Pick a shape; then the sand appears to pick; then the rocks. Shape the
/// sand into hills with a finger (and smooth it flat again). Then hold the
/// tap to fill it with water, and tip the glass so Bubbles swims in.
/// Drawn in the prototype's 1194 × 834 space and scaled to fit any iPad.
struct BuildTankView: View {
    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Step: Int, CaseIterable { case design, water, pour, home }

    @State private var step: Step = .design
    /// Always the wide tank now; the child picks how long it is with a slider.
    @State private var look: TankLook = {
        var l = TankLook()
        l.shape = .wide
        l.length = 0.6
        // No ready-made rock: the child makes their own decorations later.
        l.hasRock = false
        return l
    }()
    // Each choice only appears once the one before it is made.
    // (The shape is always wide, so the sand shows straight away.)
    @State private var shapePicked = true
    /// The child has tried the length slider (the guide says how first).
    @State private var lengthTouched = false
    @State private var sandPicked = false
    /// There's no rock step any more: once the sand is picked, the tank is ready.
    private var rockPicked: Bool { sandPicked }
    /// Sand hills shaped with a finger (see `TankLook.sandShape`).
    @State private var sandShape = Array(repeating: 0.0, count: SculptedSand.points)
    /// 0 = empty, 1 = at the line.
    @State private var water: Double = 0
    @State private var filling = false
    @State private var fillTask: Task<Void, Never>?
    /// 0 = glass upright, 1 = Bubbles is in the water.
    @State private var pour: Double = 0
    @State private var pouring = false
    /// When the glass started tipping: the pour is worked out frame by frame
    /// from this (so the glass tips first, then Bubbles slides out).
    @State private var pourStart: Date?
    static let pourDuration = 1.8
    /// When Bubbles started his happy jump (after the glass is tipped).
    @State private var jumpStart: Date?
    /// Zooming into the tank, on the way to the home tank.
    @State private var zoomIn = false
    /// When the guide stops talking (her mouth moves until then).
    @State private var guideTalkingUntil = Date.now
    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    // The hose and tap.
    @State private var hoseEnd = BuildTankView.hoseRest
    @State private var hoseConnected = false
    @State private var tapOn = false
    @State private var tapTurn: Double = 0
    /// The handle following the finger while it's twisted.
    @State private var tapDrag: Double = 0
    @State private var waterHint = ""
    /// The tap was left on: water spills over the top.
    @State private var overflowing = false
    /// How full it gets if nobody turns the tap off (1 = the line).
    static let overflowAt = 1.22

    private let design = Theme.designSize

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.designScale
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    BuildBackground()
                    Text("Build \(fishName) a home")
                        .font(Theme.font(40))
                        .foregroundStyle(Theme.ink)
                        .position(x: 230, y: 42)
                        .accessibilityAddTraits(.isHeader)
                    stepChips.position(x: 945, y: 42)
                    BuildTankStage(look: look, step: step, shapePicked: shapePicked, sandPicked: sandPicked,
                                   rockPicked: false, sandShape: $sandShape,
                                   sculptable: step == .design && sandPicked,
                                   water: water, filling: filling,
                                   pour: pourStart.map { min(1, timeline.date.timeIntervalSince($0) / Self.pourDuration) } ?? pour,
                                   time: t,
                                   jumpAge: jumpStart.map { timeline.date.timeIntervalSince($0) })
                    if step == .water { hoseLayer }
                    if step == .pour && !pouring { glassHandle }
                    buildGuide(time: t)
                    panel.frame(width: 432, height: 660).position(x: 942, y: 426)
                }
                // At the end: dive into the tank, which becomes the home tank.
                .scaleEffect(zoomIn ? 3.4 : 1, anchor: tankAnchor)
                .overlay { Theme.waterMid.opacity(zoomIn ? 1 : 0).allowsHitTesting(false) }
                .frame(width: design.width, height: design.height)
                .coordinateSpace(name: "build")
                .scaleEffect(s)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .background(Color(hex: 0xBFEDFC))
        .ignoresSafeArea()
        .sensoryFeedback(.selection, trigger: look)
        .sensoryFeedback(.success, trigger: step == .home)
        .onChange(of: guideLine, initial: true) { old, line in
            // The very first line waits a moment: the story screen before this
            // one stops the guide's voice as it closes, which cut it off.
            let first = old == line
            Task { @MainActor in
                if first { try? await Task.sleep(for: .seconds(0.6)) }
                guard line == guideLine else { return }
                let mode = GuideVoiceMode(rawValue: voiceRaw) ?? .recorded
                let d = GuideVoice.shared.say(line, guide: GuideKind(rawValue: guideRaw) ?? .turtle, mode: mode)
                guideTalkingUntil = .now.addingTimeInterval(mode == .bubbles ? 1.2 : max(0.5, d - 0.3))
            }
        }
        .onDisappear { fillTask?.cancel() }
    }

    private var fishName: String { game.bubbles?.name ?? "Bubbles" }

    private var tankAnchor: UnitPoint {
        let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
        return UnitPoint(x: r.midX / Theme.designSize.width, y: r.midY / Theme.designSize.height)
    }

    // MARK: Top chips (1 Design · 2 Water · 3 Bubbles)

    private var stepChips: some View {
        HStack(spacing: 10) {
            chip(1, "Design", .design)
            chip(2, "Water", .water)
            chip(3, fishName, .pour)
        }
        .accessibilityElement(children: .combine)
    }

    private func chip(_ n: Int, _ title: String, _ s: Step) -> some View {
        let done = step.rawValue > s.rawValue
        let now = step == s
        // Steps not reached yet are greyed out with a lock.
        let locked = step.rawValue < s.rawValue && !(s == .pour && step == .home)
        return HStack(spacing: 6) {
            Group {
                if locked {
                    Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold))
                } else if done {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy))
                } else {
                    Text("\(n)").font(Theme.font(13))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(Circle().fill(locked ? Theme.ink.opacity(0.35) : Theme.ink))
            Text(title).font(Theme.font(15))
        }
        .foregroundStyle(Theme.ink.opacity(locked ? 0.45 : 1))
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .frame(height: 38)
        .background(Capsule().fill(now ? Theme.sunshine : done ? Color(hex: 0x8EE08A) : locked ? Color(hex: 0xD5DCE3) : Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink.opacity(locked ? 0.4 : 1), lineWidth: 3))
        .accessibilityValue(locked ? "Locked" : done ? "Done" : "Now")
    }

    // MARK: Right-hand panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(kicker)
                .font(Theme.font(13))
                .tracking(1)
                .foregroundStyle(Theme.paleWater)
            Text(title)
                .font(Theme.font(30))
                .foregroundStyle(.white)
                .padding(.top, 4)
                .padding(.bottom, 14)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)
            content
            Spacer(minLength: 0)
            buttons
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.ink))
    }

    private var kicker: String {
        switch step {
        case .design: "STEP 1 OF 3"
        case .water: "STEP 2 OF 3"
        case .pour: "STEP 3 OF 3"
        case .home: "ALL DONE"
        }
    }

    private var title: String {
        switch step {
        case .design: designTitle
        case .water: "Fill it with water"
        case .pour: "Bring \(fishName) in"
        case .home: "Welcome home"
        }
    }

    private var designTitle: String {
        if !shapePicked { return "Pick a shape" }
        if !sandPicked { return "Now pick the sand" }
        return "Make it yours!"
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .design: designControls
        case .water: waterControls
        case .pour: pourControls
        case .home:
            VStack(alignment: .leading, spacing: 14) {
                Text("Splash! \(fishName) is home.")
                    .font(Theme.font(22, .bold))
                    .foregroundStyle(.white)
                Text("But wait… he’s still white. The rain washed his colours away. Let’s go and see him.")
                    .font(Theme.font(19, .bold))
                    .foregroundStyle(Theme.paleWater)
            }
        }
    }

    // MARK: Design: shape → sand → rock, revealed one by one

    private var designControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            // One shape (the wide tank): slide to make it shorter or longer.
            section("Length") {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.compress.vertical")
                        .rotationEffect(.degrees(90))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.paleWater)
                    Slider(value: Binding(get: { look.lengthValue },
                                          set: { look.length = $0; lengthTouched = true }),
                           in: 0...1, step: 0.1)
                        .tint(Theme.sunshine)
                        .accessibilityLabel("Tank length")
                        .accessibilityValue(look.lengthValue < 0.34 ? "Short" : look.lengthValue < 0.67 ? "Medium" : "Long")
                    Image(systemName: "rectangle.expand.vertical")
                        .rotationEffect(.degrees(90))
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Theme.paleWater)
                }
                .padding(.horizontal, 16)
                .frame(height: 64)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(0.12)))
            }
            if shapePicked {
                section("Sand") {
                    HStack(spacing: 12) {
                        ForEach(SandKind.allCases) { kind in
                            Button {
                                pick { look.sand = kind; sandPicked = true }
                            } label: {
                                Circle().fill(kind.color)
                                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                                    .frame(width: 62, height: 62)
                                    .padding(4)
                                    .overlay(Circle().strokeBorder(Theme.sunshine,
                                                                   lineWidth: sandPicked && look.sand == kind ? 5 : 0))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(kind.title) sand. \(kind.subtitle)")
                            .accessibilityAddTraits(sandPicked && look.sand == kind ? .isSelected : [])
                        }
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if sandPicked {
                HStack(spacing: 10) {
                    Text("✋ Drag the sand to make hills")
                        .font(Theme.font(15, .bold))
                        .foregroundStyle(Theme.paleWater)
                    Spacer(minLength: 0)
                    Button("Smooth") {
                        withAnimation(.easeInOut(duration: 0.5)) {
                            sandShape = Array(repeating: 0, count: SculptedSand.points)
                        }
                        SoundPlayer.shared.play(.whoosh, volume: 0.3)
                    }
                    .font(Theme.font(15))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(Capsule().fill(Theme.cream))
                    .buttonStyle(.plain)
                }
                .transition(.opacity)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Theme.font(18)).foregroundStyle(.white)
            content()
        }
    }

    private func pick(_ change: () -> Void) {
        withAnimation(.spring(duration: 0.35)) { change() }
        SoundPlayer.shared.play(.bubble, volume: 0.5)
    }

    private func tile<Icon: View>(_ title: String, selected: Bool, @ViewBuilder icon: () -> Icon,
                                  action: @escaping () -> Void) -> some View {
        Button {
            pick(action)
        } label: {
            VStack(spacing: 4) {
                icon()
                    .frame(width: 84, height: 64)
                Text(title).font(Theme.font(15))
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 104)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.sunshine, lineWidth: selected ? 6 : 0))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: The guide: what to do now, said out loud

    private var sandIsFlat: Bool { sandShape.allSatisfy { abs($0) < 0.005 } }

    private var guideLine: GuideLine {
        switch step {
        case .design:
            if !shapePicked { return GuideLine(id: "build_shape", text: "Let's build Bubbles a home! First, pick a shape for the tank.") }
            if !lengthTouched && !sandPicked {
                return GuideLine(id: "build_length", text: "Let's build Bubbles a home! Slide the button to make the tank shorter or longer.")
            }
            if !sandPicked { return GuideLine(id: "build_sand", text: "Lovely! Now choose a sand colour.") }
            if sandIsFlat { return GuideLine(id: "build_hills", text: "You can shape the sand! Drag up on it to make hills, or down to dig.") }
            // One step at a time: what Smooth does, then what comes next.
            return GuideLine(id: "build_ready2", text: "Great hills! Want the sand flat again? Tap Smooth. When it looks just right, tap Add water!")
        case .water:
            if !hoseConnected { return GuideLine(id: "build_hose", text: "Drag the end of the green hose to the top of the tank.") }
            if overflowing { return GuideLine(id: "build_overflow", text: "Oh no, it's overflowing! Turn the tap off, quick!") }
            if tapOn && water >= 1 { return GuideLine(id: "build_full", text: "It's full! Quick, turn the tap off!") }
            if tapOn { return GuideLine(id: "build_filling", text: "Splash! Turn the tap off when the water reaches the dotted line.") }
            return GuideLine(id: "build_tap2", text: "Now turn the tap on! Twist the handle on the wall, or press the big tap button.")
        case .pour, .home:
            return GuideLine(id: "build_pour2", text: "The water's ready! Pick up the glass and slide it over the tank, so Bubbles can swim in!")
        }
    }

    /// The guide at the bottom, and a hand showing how to shape the sand.
    @ViewBuilder
    private func buildGuide(time t: Double) -> some View {
        if jumpStart == nil {
            GuideSpeaker(kind: GuideKind(rawValue: guideRaw) ?? .turtle, text: guideLine.text, time: t,
                         talking: Date.now < guideTalkingUntil, size: 96, fontSize: 20)
                .frame(width: 680, alignment: .leading)
                .position(x: 370, y: 772)
                .animation(.spring(duration: 0.35), value: guideLine)
                .allowsHitTesting(false)
        }
        if step == .water && jumpStart == nil {
            if !hoseConnected {
                // Pick up the hose end and slide it onto the rim.
                GestureHand(motion: .drag(from: Self.hoseRest, to: hoseClip), time: t, size: 56)
            } else if tapNeedsTurning {
                // Grip the handle and twist it, like a real tap.
                GestureHand(motion: .turn(center: CGPoint(x: 70, y: 96), radius: 30, clockwise: !tapOn), time: t, size: 52)
            }
        }
        if step == .pour && !pouring && jumpStart == nil {
            // Pick up the glass and slide it over the tank.
            let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
            GestureHand(motion: .drag(from: CGPoint(x: r.maxX - 20, y: r.minY - 70),
                                      to: CGPoint(x: r.midX + r.width * 0.12, y: r.minY - 30)),
                        time: t, size: 56)
        }
        if step == .design && rockPicked && sandIsFlat {
            // Show the gesture: a finger sliding up and down on the sand.
            let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
            let sandTop = r.maxY - r.height * 0.2
            PointingHand(direction: .up, size: 52, time: 0)
                .position(x: r.midX + r.width * 0.22, y: sandTop + 40 - 60 * CGFloat(abs(sin(t * 1.4))))
                .allowsHitTesting(false)
        }
    }

    // MARK: Water: connect the hose, turn the tap on, turn it off at the line

    /// Where the hose clips on: the left side of the tank's rim.
    private var hoseClip: CGPoint {
        let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
        let rim = TankOutline.rimWidth(for: look.shape, in: r)
        return CGPoint(x: r.midX - rim / 2 + 34, y: r.minY - 4)
    }

    private var waterControls: some View {
        VStack(spacing: 18) {
            Text(waterInstruction)
                .font(Theme.font(19, .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .contentTransition(.opacity)
                .animation(.easeInOut, value: waterInstruction)

            Button(action: toggleTap) {
                VStack(spacing: 8) {
                    TapWheel(turn: tapTurn + tapDrag)
                        .frame(width: 84, height: 84)
                    Text(tapOn ? "Turn it off" : "Turn it on")
                        .font(Theme.font(20))
                }
                .foregroundStyle(Theme.ink)
                .frame(width: 200, height: 200)
                .background(Circle().fill(tapOn ? Theme.coral : Theme.sunshine))
                .overlay(Circle().strokeBorder(.white, lineWidth: 6))
                .phaseAnimator([false, true]) { view, big in
                    // Breathes while it's time to turn the tap (on, or off at the line).
                    view.scaleEffect(tapNeedsTurning && big ? 1.06 : 1)
                } animation: { _ in .easeInOut(duration: 0.7) }
                .background(Circle().fill(.black.opacity(0.25)).offset(y: 6))
            }
            .buttonStyle(.plain)
            // A twist on the big button turns the tap too.
            .simultaneousGesture(TwistToTurn.gesture(enabled: hoseConnected, drag: $tapDrag, onTurn: toggleTap))
            .disabled(!hoseConnected)
            .opacity(hoseConnected ? 1 : 0.45)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(tapOn ? "Turn the tap off" : "Turn the tap on")
            .accessibilityValue("\(Int(water * 100)) percent full")

            ProgressView(value: min(1, water))
                .tint(water >= 1 ? Theme.coral : Theme.waterMid)
                .scaleEffect(x: 1, y: 3)
                .padding(.horizontal, 40)
            Text(overflowing ? "Overflowing!" : water >= 1 ? "Full to the line!" : "\(Int(water * 100))% full")
                .font(Theme.font(20))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
        }
    }

    /// Time to turn the tap: on (hose ready, not full) or off (full).
    private var tapNeedsTurning: Bool {
        hoseConnected && ((!tapOn && water < 0.95) || (tapOn && water >= 0.9))
    }

    private var waterInstruction: String {
        if !hoseConnected { return "Drag the end of the green hose to the top of the tank." }
        if overflowing { return "Oh no, it's overflowing! Turn the tap off!" }
        if tapOn && water >= 1 { return "It's full! Quick, turn the tap off!" }
        if tapOn { return "Splash! Turn the tap off when the water reaches the dotted line." }
        if water > 0 && water < 0.95 { return waterHint.isEmpty ? "A bit more! Fill it up to the line." : waterHint }
        return "Now turn the tap on!"
    }

    /// The hose end was dropped: clip it on if it's near the rim.
    private func dropHose(at point: CGPoint) {
        if hypot(point.x - hoseClip.x, point.y - hoseClip.y) < 110 {
            withAnimation(.spring(duration: 0.35)) {
                hoseEnd = hoseClip
                hoseConnected = true
            }
            SoundPlayer.shared.play(.glass, volume: 0.6)
        } else {
            withAnimation(.spring(duration: 0.4)) { hoseEnd = Self.hoseRest }
        }
    }

    private func toggleTap() {
        guard hoseConnected else { return }
        tapOn.toggle()
        withAnimation(.spring(duration: 0.5)) { tapTurn += tapOn ? 120 : -120 }
        SoundPlayer.shared.play(tapOn ? .whoosh : .bubble, volume: 0.5)
        if tapOn {
            filling = true
            waterHint = ""
            fillTask?.cancel()
            fillTask = Task {
                while !Task.isCancelled && tapOn {
                    try? await Task.sleep(for: .milliseconds(33))
                    // It doesn't stop by itself: past the line it overflows.
                    water = min(Self.overflowAt, water + 0.007)
                    if water >= Self.overflowAt, !overflowing {
                        overflowing = true
                        SoundPlayer.shared.play(.whoosh, volume: 0.7)
                    }
                }
            }
        } else {
            filling = false
            fillTask?.cancel()
            if overflowing || water > 1.04 {
                // Too much: a little water is let out, back to the line.
                overflowing = false
                waterHint = "Oops, too much! I'll let a little out. Next time stop at the line."
                Task {
                    try? await Task.sleep(for: .seconds(0.4))
                    withAnimation(.easeInOut(duration: 1.2)) { water = 1 }
                    try? await Task.sleep(for: .seconds(1.6))
                    reachedLine()
                }
            } else if water >= 0.95 {
                water = 1
                reachedLine()
            } else if water > 0 {
                waterHint = "Not full yet! Turn it on again and stop at the line."
            }
        }
    }

    /// VoiceOver: one action connects the hose and fills it.
    private func fillAll() {
        hoseEnd = hoseClip
        hoseConnected = true
        withAnimation(.easeInOut(duration: 1)) { water = 1 }
        reachedLine()
    }

    private func reachedLine() {
        filling = false
        tapOn = false
        SoundPlayer.shared.play(.sparkle)
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.spring(duration: 0.4)) { step = .pour }
        }
    }

    static let hoseRest = CGPoint(x: 150, y: 588)

    /// The tap on the wall, the hose and the water pouring out of it.
    private var hoseLayer: some View {
        let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
        let sandTop = r.maxY - r.height * 0.2
        let lineY = r.minY + r.height * 0.15
        let waterY = sandTop - (sandTop - lineY) * water
        let nozzle = CGPoint(x: 70, y: 168)
        let end = hoseEnd
        return ZStack(alignment: .topLeading) {
            // A real chrome tap on the wall: flange, pipe, valve, spout, handle.
            WallTap(waterOn: tapOn && hoseConnected)
                .frame(width: 130, height: 120)
                .position(x: 61, y: 132)
                .allowsHitTesting(false)
            TapWheel(turn: tapTurn + tapDrag)
                .frame(width: 64, height: 64)
                .padding(16)
                .contentShape(Rectangle())
                .modifier(TwistToTurn(enabled: hoseConnected, drag: $tapDrag, onTurn: toggleTap))
                .position(x: nozzle.x, y: 96)
                .accessibilityLabel(tapOn ? "Turn the tap off" : "Turn the tap on")

            // The hose: a soft curve from the tap to its end.
            Path { p in
                p.move(to: nozzle)
                p.addCurve(to: end,
                           control1: CGPoint(x: nozzle.x, y: nozzle.y + 220),
                           control2: CGPoint(x: end.x - (hoseConnected ? 0 : 60), y: end.y - (hoseConnected ? 160 : -40)))
            }
            .stroke(Theme.ink, style: StrokeStyle(lineWidth: 22, lineCap: .round))
            Path { p in
                p.move(to: nozzle)
                p.addCurve(to: end,
                           control1: CGPoint(x: nozzle.x, y: nozzle.y + 220),
                           control2: CGPoint(x: end.x - (hoseConnected ? 0 : 60), y: end.y - (hoseConnected ? 160 : -40)))
            }
            .stroke(Theme.leaf, style: StrokeStyle(lineWidth: 14, lineCap: .round))

            // Water pouring from the hose into the tank.
            if tapOn && hoseConnected {
                let top = end.y + 18
                Rectangle().fill(Theme.waterMid.opacity(0.9))
                    .overlay(Rectangle().strokeBorder(Theme.ink.opacity(0.6), lineWidth: 2))
                    .frame(width: 14, height: max(0, waterY - top))
                    .position(x: end.x, y: top + max(0, waterY - top) / 2)
                ForEach(0..<3, id: \.self) { k in
                    Circle().stroke(.white, lineWidth: 2)
                        .frame(width: 10 + CGFloat(k) * 6, height: 10 + CGFloat(k) * 6)
                        .position(x: end.x + CGFloat(k - 1) * 14, y: waterY - 6)
                }
            }

            // Left on too long: water spills over the rim and down onto the table.
            if overflowing {
                ForEach([r.minX + 6, r.maxX - 6], id: \.self) { x in
                    Rectangle().fill(Theme.waterMid.opacity(0.8))
                        .frame(width: 10, height: 626 - r.minY)
                        .position(x: x, y: (r.minY + 626) / 2)
                }
                Ellipse().fill(Theme.waterMid.opacity(0.55))
                    .overlay(Ellipse().strokeBorder(Theme.ink.opacity(0.4), lineWidth: 2))
                    .frame(width: r.width + 120, height: 26)
                    .position(x: r.midX, y: 612)
                    .allowsHitTesting(false)
            }

            // The hose end: drag it onto the rim.
            RoundedRectangle(cornerRadius: 6).fill(Theme.leafDark)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink, lineWidth: 4))
                .frame(width: 30, height: 40)
                .rotationEffect(.degrees(hoseConnected ? 0 : -70))
                .overlay {
                    if !hoseConnected {
                        Circle().stroke(Theme.sunshine, lineWidth: 4)
                            .frame(width: 70, height: 70)
                            .scaleEffect(1 + 0.12 * sin(Date.now.timeIntervalSinceReferenceDate * 4))
                    }
                }
                .frame(width: 80, height: 80)
                .contentShape(Rectangle())
                .position(end)
                .gesture(
                    DragGesture(coordinateSpace: .named("build"))
                        .onChanged { hoseEnd = $0.location }
                        .onEnded { dropHose(at: $0.location) },
                    including: hoseConnected ? .none : .all
                )
                .accessibilityLabel("Hose end")
                .accessibilityAction { dropHose(at: hoseClip) }

            if !hoseConnected {
                // Where it clips on.
                Circle().strokeBorder(Theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .frame(width: 60, height: 60)
                    .position(hoseClip)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: Theme.designSize.width, height: Theme.designSize.height, alignment: .topLeading)
    }

    // MARK: Pour: tip the glass

    private var pourControls: some View {
        VStack(spacing: 24) {
            Text("The water is ready. Tip the glass so \(fishName) can swim into his new home.")
                .font(Theme.font(19, .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Button(action: tipCup) {
                VStack(spacing: 10) {
                    CupOutline()
                        .fill(Color(hex: 0xE8F7FC))
                        .overlay(CupOutline().stroke(Theme.ink, lineWidth: 4))
                        .frame(width: 60, height: 64)
                        .rotationEffect(.degrees(-25))
                    Text("Tip the glass").font(Theme.font(22))
                }
                .foregroundStyle(Theme.ink)
                .frame(width: 200, height: 200)
                .background(Circle().fill(Theme.paleWater))
                .overlay(Circle().strokeBorder(Theme.cream, lineWidth: 6))
            }
            .buttonStyle(.plain)
            .disabled(pouring)
            .frame(maxWidth: .infinity)
        }
    }

    /// The glass in the stage can be picked up: slide it towards the tank and it tips.
    private var glassHandle: some View {
        let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
        return Color.black.opacity(0.001)
            .frame(width: 130, height: 130)
            .contentShape(Rectangle())
            .position(x: r.maxX - 20, y: r.minY - 70)
            .gesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .named("build"))
                    .onChanged { value in
                        // Follows the finger a little, then tips once it's slid far enough.
                        let towardsTank = max(0, -value.translation.width) + max(0, value.translation.height * 0.3)
                        if towardsTank > 70 { tipCup() }
                    }
            )
            .accessibilityLabel("Glass with \(fishName)")
            .accessibilityAction { tipCup() }
    }

    private func tipCup() {
        guard !pouring else { return }
        pouring = true
        SoundPlayer.shared.play(.whoosh)
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.2)) { pour = 1 }
        } else {
            pourStart = .now
        }
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.3 : Self.pourDuration))
            pour = 1
            SoundPlayer.shared.play(.bubble)
            // Bubbles swims round, then leaps right out of the water for joy:
            // "I love my new home!"
            jumpStart = .now
            try? await Task.sleep(for: .seconds(1.2))
            SoundPlayer.shared.play(.whoosh, volume: 0.6)
            try? await Task.sleep(for: .seconds(1.2))
            SoundPlayer.shared.play(.bubble, volume: 0.8)
            try? await Task.sleep(for: .seconds(0.2))
            SoundPlayer.shared.play(.yay, volume: 0.8)
            try? await Task.sleep(for: .seconds(1.6))
            // Dive into the tank, and it becomes the home tank (no extra screen).
            withAnimation(.easeIn(duration: 0.9)) { zoomIn = true }
            try? await Task.sleep(for: .seconds(0.85))
            var finished = look
            finished.sandShape = sandShape
            game.finishBuilding(finished)
        }
    }

    // MARK: Back / Next

    @ViewBuilder
    private var buttons: some View {
        switch step {
        case .design:
            // No Back here: the story is over, this is the child's own tank now.
            Button("Add water") { go(to: .water) }
                .buttonStyle(PanelButtonStyle(primary: true))
                .disabled(!rockPicked)
                .opacity(rockPicked ? 1 : 0.5)
        case .water, .pour:
            EmptyView()
        case .home:
            Button("See my tank") {
                SoundPlayer.shared.play(.sparkle)
                var finished = look
                finished.sandShape = sandShape
                withAnimation(.easeInOut(duration: 0.4)) { game.finishBuilding(finished) }
            }
            .buttonStyle(PanelButtonStyle(primary: true))
        }
    }

    private func go(to next: Step) {
        tapOn = false
        filling = false
        fillTask?.cancel()
        if next.rawValue <= Step.water.rawValue {
            water = 0
            pour = 0
            pourStart = nil
            pouring = false
        }
        withAnimation(.spring(duration: 0.35)) { step = next }
    }
}

// MARK: - The tank on its table

/// Everything on the left: the table, the tank, sand, rock, water, the tap,
/// the glass and Bubbles.
private struct BuildTankStage: View {
    let look: TankLook
    let step: BuildTankView.Step
    let shapePicked: Bool
    let sandPicked: Bool
    let rockPicked: Bool
    @Binding var sandShape: [Double]
    let sculptable: Bool
    let water: Double
    let filling: Bool
    let pour: Double
    let time: Double
    /// Seconds since Bubbles began his happy jump (nil before).
    var jumpAge: Double? = nil

    @State private var lastSculpt: CGPoint?

    var body: some View {
        let r = TankOutline.frame(for: look.shape, length: look.lengthValue)
        let level = step.rawValue > BuildTankView.Step.water.rawValue ? 1 : water
        let sandTop = r.maxY - r.height * 0.2
        let lineY = r.minY + r.height * 0.15
        let waterY = sandTop - (sandTop - lineY) * level
        let middle = sandShape.isEmpty ? 0 : sandShape[sandShape.count / 2]
        ZStack(alignment: .topLeading) {
            // Table.
            RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0xC98A5B))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.ink, lineWidth: 4))
                .frame(width: 580, height: 32).position(x: 367, y: 626)
            ForEach([118.0, 600.0], id: \.self) { x in
                Rectangle().fill(Color(hex: 0xA86B3E))
                    .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 4))
                    .frame(width: 28, height: 76).position(x: x, y: 677)
            }

            if !shapePicked {
                // No tank yet: a dashed space waiting for one.
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(Theme.ink.opacity(0.45), style: StrokeStyle(lineWidth: 5, dash: [16, 12]))
                    .frame(width: 420, height: 360)
                    .position(x: 367, y: 420)
                Text("Pick a shape →")
                    .font(Theme.font(28))
                    .foregroundStyle(Theme.ink.opacity(0.6))
                    .position(x: 367, y: 420)
            } else {
                // Inside the glass.
                ZStack(alignment: .topLeading) {
                    Color(hex: 0xF2FBFE)
                    if level > 0 {
                        Rectangle().fill(Theme.waterMid.opacity(0.85))
                            .frame(width: r.width + 20, height: max(0, r.maxY - waterY))
                            .position(x: r.midX, y: (waterY + r.maxY) / 2)
                    }
                    if sandPicked {
                        let sand = SculptedSand(top: sandTop, rect: r, heights: sandShape)
                        sand.fill(look.sand.color)
                        SandGrains(rect: r).fill(Theme.ink.opacity(0.18)).mask { sand }
                        sand.stroke(Theme.ink, lineWidth: 3)
                    }
                    if rockPicked {
                        RockArt(kind: look.rock)
                            .frame(width: r.width * 0.42, height: r.height * 0.2)
                            .position(x: r.midX, y: sandTop - CGFloat(middle) * r.height + 4 - r.height * 0.07)
                    }
                    if step == .home {
                        BubblesFishView(paint: FishPaint(), scale: 0.5, time: time)
                            .scaleEffect(x: cos(time * 0.4) > 0 ? 1 : -1, y: 1)
                            .position(x: r.midX + sin(time * 0.4) * r.width * 0.22,
                                      y: (waterY + sandTop) / 2 - 20 + sin(time * 1.7) * 8)
                    }
                    if step == .water && level < 1 {
                        // The dashed "fill to here" line.
                        Path { p in
                            p.move(to: CGPoint(x: r.minX, y: lineY))
                            p.addLine(to: CGPoint(x: r.maxX, y: lineY))
                        }
                        .stroke(Theme.ink.opacity(0.55), style: StrokeStyle(lineWidth: 3, dash: [14, 10]))
                    }
                }
                .frame(width: Theme.designSize.width, height: Theme.designSize.height)
                .mask(alignment: .topLeading) { TankOutline(kind: look.shape).path(in: r).fill(.black) }

                // The glass outline and rim.
                TankOutline(kind: look.shape).path(in: r)
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: 6, lineJoin: .round))
                Capsule().fill(Theme.ink)
                    .frame(width: TankOutline.rimWidth(for: look.shape, in: r), height: 12)
                    .position(x: r.midX, y: r.minY)

                // Shaping the sand with a finger.
                if sculptable {
                    Color.clear
                        .frame(width: r.width, height: r.height)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { sculpt(at: $0.location, in: r) }
                                .onEnded { _ in lastSculpt = nil }
                        )
                        .position(x: r.midX, y: r.midY)
                        .accessibilityHidden(true)
                }
            }


            if let age = jumpAge {
                HappyJump(age: age, time: time, tank: r,
                           waterY: r.maxY - r.height * 0.2 - (r.maxY - r.height * 0.2 - (r.minY + r.height * 0.15)) * level,
                           sandTop: r.maxY - r.height * 0.2)
            }

            // The glass with Bubbles, tipping into the tank.
            if step == .pour && jumpAge == nil {
                PouringGlass(tank: r, pour: pour, time: time)
            }
        }
        .frame(width: Theme.designSize.width, height: Theme.designSize.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// Dragging up raises the sand under the finger, dragging down digs it;
    /// neighbours follow softly so it stays a smooth hill.
    private func sculpt(at point: CGPoint, in r: CGRect) {
        defer { lastSculpt = point }
        guard let last = lastSculpt, !sandShape.isEmpty else { return }
        let lift = Double(last.y - point.y) / Double(r.height)
        guard abs(lift) > 0.0005 else { return }
        let n = sandShape.count
        let centre = Double(point.x / r.width) * Double(n - 1)
        var shaped = sandShape
        for i in 0..<n {
            let d = Double(i) - centre
            let weight = exp(-d * d / (2 * 1.7 * 1.7))
            shaped[i] = min(0.17, max(-0.07, shaped[i] + lift * weight * 1.3))
        }
        sandShape = shaped
    }

    private var accessibilityText: String {
        guard shapePicked else { return "An empty table, waiting for a tank" }
        var parts = ["A \(look.shape.title.lowercased()) tank"]
        if sandPicked { parts.append("\(look.sand.title.lowercased()) sand") }
        if rockPicked { parts.append("a \(look.rock.title.lowercased())") }
        if step == .home { parts.append("full of water, with Bubbles swimming") }
        return parts.joined(separator: ", ")
    }
}

/// The sand, with the hills the child shaped: a smooth curve through
/// `heights` (share of the tank's height above the usual sand line).
nonisolated struct SculptedSand: Shape {
    static let points = 16

    var top: CGFloat
    var rect: CGRect
    var heights: [Double]

    var animatableData: AnimatableVector {
        get { AnimatableVector(values: heights) }
        set { heights = newValue.values }
    }

    func path(in _: CGRect) -> Path {
        let n = max(2, heights.count)
        let left = rect.minX - 10, width = rect.width + 20
        let pts: [CGPoint] = (0..<n).map { i in
            let h = i < heights.count ? heights[i] : 0
            // A gentle natural slope underneath, like the old sand hill.
            let base = top + 6 - CGFloat(i) / CGFloat(n - 1) * 10
            return CGPoint(x: left + width * CGFloat(i) / CGFloat(n - 1), y: base - CGFloat(h) * rect.height)
        }
        var p = Path()
        p.move(to: pts[0])
        for i in 1..<n {
            let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
            p.addQuadCurve(to: mid, control: pts[i - 1])
        }
        p.addLine(to: pts[n - 1])
        p.addLine(to: CGPoint(x: rect.maxX + 10, y: rect.maxY + 10))
        p.addLine(to: CGPoint(x: rect.minX - 10, y: rect.maxY + 10))
        p.closeSubpath()
        return p
    }
}

/// A list of numbers SwiftUI can animate (so "Smooth" flattens the sand gently).
nonisolated struct AnimatableVector: VectorArithmetic {
    var values: [Double]

    static var zero: AnimatableVector { AnimatableVector(values: []) }

    static func + (a: AnimatableVector, b: AnimatableVector) -> AnimatableVector {
        let n = max(a.values.count, b.values.count)
        return AnimatableVector(values: (0..<n).map { (a.values[safe: $0] ?? 0) + (b.values[safe: $0] ?? 0) })
    }

    static func - (a: AnimatableVector, b: AnimatableVector) -> AnimatableVector {
        let n = max(a.values.count, b.values.count)
        return AnimatableVector(values: (0..<n).map { (a.values[safe: $0] ?? 0) - (b.values[safe: $0] ?? 0) })
    }

    mutating func scale(by rhs: Double) { values = values.map { $0 * rhs } }

    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
}

nonisolated private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

/// Little grains scattered in the sand (masked to the sand shape).
nonisolated private struct SandGrains: Shape {
    var rect: CGRect

    func path(in _: CGRect) -> Path {
        var p = Path()
        for k in 0..<70 {
            let x = rect.minX + CGFloat((k * 61) % 100) / 100 * rect.width
            let y = rect.minY + rect.height * (0.55 + CGFloat((k * 37) % 45) / 100)
            let r: CGFloat = k.isMultiple(of: 3) ? 3 : 2
            p.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        return p
    }
}

// MARK: - Shapes

/// The three tank shapes. In the big picture each one has its own frame.
nonisolated struct TankOutline: Shape {
    var kind: TankShapeKind

    /// Where each tank sits on the table (prototype space).
    /// The wide tank grows from its middle with the length slider.
    static func frame(for kind: TankShapeKind, length: Double) -> CGRect {
        let r = frame(for: kind)
        guard kind == .wide else { return r }
        let width = 340 + 220 * min(1, max(0, length))
        return CGRect(x: r.midX - width / 2, y: r.minY, width: width, height: r.height)
    }

    static func frame(for kind: TankShapeKind) -> CGRect {
        switch kind {
        case .round: CGRect(x: 135, y: 222, width: 465, height: 384)
        case .classic: CGRect(x: 205, y: 190, width: 325, height: 416)
        case .wide: CGRect(x: 105, y: 330, width: 525, height: 276)
        }
    }

    static func rimWidth(for kind: TankShapeKind, in r: CGRect) -> CGFloat {
        kind == .round ? r.width * 0.82 : r.width + 12
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        switch kind {
        case .round:
            let top = r.minY, left = r.minX, right = r.maxX
            p.move(to: CGPoint(x: left + r.width * 0.12, y: top))
            p.addCurve(to: CGPoint(x: r.midX, y: r.maxY),
                       control1: CGPoint(x: left - r.width * 0.12, y: top + r.height * 0.45),
                       control2: CGPoint(x: left + r.width * 0.05, y: r.maxY))
            p.addCurve(to: CGPoint(x: right - r.width * 0.12, y: top),
                       control1: CGPoint(x: right - r.width * 0.05, y: r.maxY),
                       control2: CGPoint(x: right + r.width * 0.12, y: top + r.height * 0.45))
            p.closeSubpath()
        case .classic, .wide:
            p.addRoundedRect(in: r, cornerSize: CGSize(width: 18, height: 18), style: .continuous)
        }
        return p
    }
}

nonisolated private struct CupOutline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - r.width * 0.1, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.1, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Pebbles, a big rock or a rock arch.
struct RockArt: View {
    var kind: StarterRock

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            switch kind {
            case .pebbles:
                ZStack {
                    ForEach(Array(pebbles.enumerated()), id: \.offset) { _, p in
                        Ellipse().fill(p.2 ? Theme.rockLight : Theme.rock)
                            .overlay(Ellipse().stroke(Theme.ink, lineWidth: 2.5))
                            .frame(width: w * 0.22, height: h * 0.34)
                            .position(x: w * p.0, y: h * p.1)
                    }
                }
            case .bigRock:
                RockBlob().fill(Theme.rock)
                    .overlay(RockBlob().stroke(Theme.ink, lineWidth: 3))
            case .arch:
                ZStack {
                    ArchShape(inner: false).fill(Theme.rock)
                    ArchShape(inner: true).fill(Color(hex: 0x2F4E68))
                    ArchShape(inner: false).stroke(Theme.ink, lineWidth: 3)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private let pebbles: [(CGFloat, CGFloat, Bool)] = [
        (0.15, 0.78, false), (0.35, 0.82, true), (0.55, 0.78, false), (0.78, 0.82, true),
        (0.27, 0.55, true), (0.5, 0.52, false), (0.7, 0.57, true),
    ]
}

nonisolated private struct RockBlob: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.midX - r.width * 0.05, y: r.minY),
                   control1: CGPoint(x: r.minX, y: r.midY), control2: CGPoint(x: r.minX + r.width * 0.2, y: r.minY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.maxY),
                   control1: CGPoint(x: r.maxX - r.width * 0.15, y: r.minY), control2: CGPoint(x: r.maxX, y: r.midY))
        p.closeSubpath()
        return p
    }
}

nonisolated private struct ArchShape: Shape {
    var inner: Bool

    func path(in r: CGRect) -> Path {
        var p = Path()
        let k: CGFloat = inner ? 0.55 : 1
        let w = r.width * k, h = r.height * (inner ? 0.62 : 1)
        let rect = CGRect(x: r.midX - w / 2, y: r.maxY - h, width: w, height: h)
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                   control1: CGPoint(x: rect.minX, y: rect.minY - h * 0.33),
                   control2: CGPoint(x: rect.maxX, y: rect.minY - h * 0.33))
        p.closeSubpath()
        return p
    }
}

// MARK: - Background and buttons

private struct BuildBackground: View {
    var body: some View {
        Canvas { context, _ in
            var sea = Path()
            sea.move(to: CGPoint(x: 0, y: 600))
            sea.addCurve(to: CGPoint(x: 1194, y: 590), control1: CGPoint(x: 400, y: 570), control2: CGPoint(x: 800, y: 630))
            sea.addLine(to: CGPoint(x: 1194, y: 834))
            sea.addLine(to: CGPoint(x: 0, y: 834))
            context.fill(sea, with: .color(Color(hex: 0x9DE0EE)))
            var sand = Path()
            sand.move(to: CGPoint(x: 0, y: 700))
            sand.addCurve(to: CGPoint(x: 1194, y: 690), control1: CGPoint(x: 300, y: 680), control2: CGPoint(x: 800, y: 730))
            sand.addLine(to: CGPoint(x: 1194, y: 834))
            sand.addLine(to: CGPoint(x: 0, y: 834))
            context.fill(sand, with: .color(Theme.sand))
        }
        .frame(width: Theme.designSize.width, height: Theme.designSize.height)
        .accessibilityHidden(true)
    }
}

/// Big pill buttons on the navy panel: yellow "Next", outlined "Back".
private struct PanelButtonStyle: ButtonStyle {
    var primary: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(22))
            .foregroundStyle(primary ? Theme.ink : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background(Capsule().fill(primary ? Theme.sunshine : Theme.ink))
            .overlay(Capsule().strokeBorder(.white, lineWidth: 3))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .contentShape(Capsule())
    }
}

#Preview(traits: .landscapeLeft) {
    BuildTankView()
        .environment(GameState(store: .inMemory()))
}

/// The red wheel on top of the tap (it turns when you turn the water on/off).
/// A real tap's chrome cross handle, seen from the front, with a red/blue cap.
private struct TapWheel: View {
    var turn: Double

    private static let chrome = LinearGradient(colors: [Color(hex: 0xFFFFFF), Color(hex: 0xC9D2DC), Color(hex: 0x8A97A6), Color(hex: 0xDDE3EA)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                // Four rounded arms.
                ForEach(0..<4, id: \.self) { k in
                    Capsule()
                        .fill(Self.chrome)
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: max(2, d * 0.05)))
                        .overlay(alignment: .top) {
                            // The round knob at the end of each arm.
                            Circle().fill(Self.chrome)
                                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: max(2, d * 0.05)))
                                .frame(width: d * 0.3, height: d * 0.3)
                                .offset(y: -d * 0.06)
                        }
                        .frame(width: d * 0.2, height: d * 0.5)
                        .offset(y: -d * 0.22)
                        .rotationEffect(.degrees(Double(k) * 90 + 45))
                }
                // The hub, with a shine.
                Circle().fill(Self.chrome)
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: max(2, d * 0.05)))
                    .frame(width: d * 0.42, height: d * 0.42)
                // Hot/cold cap: red and blue halves.
                Circle()
                    .fill(AngularGradient(colors: [Theme.alertRed, Theme.alertRed, Color(hex: 0x3B82F6), Color(hex: 0x3B82F6), Theme.alertRed],
                                          center: .center))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: max(1.5, d * 0.035)))
                    .frame(width: d * 0.2, height: d * 0.2)
                Ellipse().fill(.white.opacity(0.7))
                    .frame(width: d * 0.1, height: d * 0.05)
                    .offset(x: -d * 0.06, y: -d * 0.1)
            }
            .frame(width: d, height: d)
            .rotationEffect(.degrees(turn))
            .shadow(color: .black.opacity(0.3), radius: d * 0.04, y: d * 0.04)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// The chrome tap body on the wall: a round wall plate, the pipe, the valve
/// the handle sits on, and the spout curving down to the hose.
private struct WallTap: View {
    var waterOn: Bool

    private static let chrome = LinearGradient(colors: [Color(hex: 0xF4F7FA), Color(hex: 0xB9C4CF), Color(hex: 0x7F8C9B), Color(hex: 0xD3DAE2)],
                                               startPoint: .top, endPoint: .bottom)

    var body: some View {
        // Laid out in a 130 × 120 box; the spout's mouth is at (24 + 70 - 46 …) = the hose nozzle.
        Canvas { context, size in
            let ink = GraphicsContext.Shading.color(Theme.ink)
            let metal = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Color(hex: 0xF4F7FA), Color(hex: 0xB9C4CF), Color(hex: 0x7F8C9B), Color(hex: 0xD3DAE2)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
            // Wall plate.
            let plate = Path(ellipseIn: CGRect(x: -6, y: 24, width: 34, height: 52))
            context.fill(plate, with: metal)
            context.stroke(plate, with: ink, lineWidth: 4)
            // Pipe out from the wall.
            let pipe = Path(roundedRect: CGRect(x: 14, y: 38, width: 66, height: 24), cornerRadius: 8)
            context.fill(pipe, with: metal)
            context.stroke(pipe, with: ink, lineWidth: 4)
            // The valve body the handle sits on.
            let valve = Path(roundedRect: CGRect(x: 58, y: 8, width: 32, height: 46), cornerRadius: 9)
            context.fill(valve, with: metal)
            context.stroke(valve, with: ink, lineWidth: 4)
            // Spout curving down to where the hose goes on.
            var spout = Path()
            spout.move(to: CGPoint(x: 64, y: 58))
            spout.addLine(to: CGPoint(x: 64, y: 92))
            spout.addLine(to: CGPoint(x: 84, y: 92))
            spout.addLine(to: CGPoint(x: 84, y: 58))
            spout.closeSubpath()
            context.fill(spout, with: metal)
            context.stroke(spout, with: ink, lineWidth: 4)
            // A shine along the pipe.
            context.fill(Path(roundedRect: CGRect(x: 20, y: 42, width: 52, height: 5), cornerRadius: 2.5),
                         with: .color(.white.opacity(0.7)))
            // A drip when it's off, so it looks like real water lives in there.
            if !waterOn {
                context.fill(Path(ellipseIn: CGRect(x: 70, y: 98, width: 7, height: 10)), with: .color(Color(hex: 0x7FD3E8)))
            }
        }
    }
}

/// Bubbles in his new home: he swims round once, leaps right out of the
/// water (splash!), flips, dives back in, and says he loves his new home,
/// with hearts.
private struct HappyJump: View {
    let age: Double
    let time: Double
    let tank: CGRect
    let waterY: CGFloat
    let sandTop: CGFloat

    var body: some View {
        let swimY = (waterY + sandTop) / 2 - 10
        let leapStart = 1.2, leapEnd = 2.4
        let pos: CGPoint
        let tilt: Double
        let flip: CGFloat
        if age < leapStart {
            // A happy little swim towards the middle.
            let p = CGFloat(age / leapStart)
            pos = CGPoint(x: tank.midX - tank.width * 0.28 + tank.width * 0.24 * p,
                          y: swimY + CGFloat(sin(age * 6)) * 6)
            tilt = -8
            flip = 1
        } else if age < leapEnd {
            // The leap: up out of the water and back down.
            let p = (age - leapStart) / (leapEnd - leapStart)
            let height = swimY - tank.minY + 150
            pos = CGPoint(x: tank.midX - tank.width * 0.04 + tank.width * 0.2 * CGFloat(p),
                          y: swimY - CGFloat(sin(p * .pi)) * height)
            tilt = -45 + 90 * p
            flip = 1
        } else {
            // Back in the water, turning to face you, bobbing happily.
            let p = min(1, (age - leapEnd) / 0.6)
            pos = CGPoint(x: tank.midX + tank.width * 0.16 - tank.width * 0.16 * CGFloat(p),
                          y: swimY + CGFloat(sin(age * 3)) * 5)
            tilt = 0
            flip = CGFloat(cos(p * .pi))
        }
        let splashes = [leapStart, leapEnd]
        return ZStack(alignment: .topLeading) {
            ForEach(splashes.indices, id: \.self) { i in
                let s = age - splashes[i]
                if s > 0 && s < 0.8 {
                    let x = i == 0 ? tank.midX - tank.width * 0.04 : tank.midX + tank.width * 0.16
                    ForEach(0..<7, id: \.self) { k in
                        let a = Double(k) / 6 * .pi
                        Circle().fill(Theme.waterMid)
                            .overlay(Circle().stroke(Theme.ink, lineWidth: 2))
                            .frame(width: 12, height: 12)
                            .position(x: Double(x) - cos(a) * 70 * s * 1.6,
                                      y: Double(waterY) - sin(a) * 90 * s * 1.6 + 120 * s * s)
                            .opacity(1 - s / 0.8)
                    }
                    Ellipse().stroke(.white, lineWidth: 3)
                        .frame(width: 60 + 120 * s, height: 14 + 20 * s)
                        .position(x: x, y: waterY)
                        .opacity(1 - s / 0.8)
                }
            }

            BubblesFishView(paint: FishPaint(), scale: 0.5, time: time * 2)
                .scaleEffect(x: flip, y: 1)
                .rotationEffect(.degrees(tilt))
                .position(pos)

            if age > 1.6 {
                let appear = min(1, (age - 1.6) / 0.3)
                SpeechBubble(text: "I love my new home! 💛", fontSize: 26)
                    .fixedSize()
                    .scaleEffect(0.6 + 0.4 * appear)
                    .opacity(appear)
                    .position(x: tank.midX, y: tank.minY - 110)
                ForEach(0..<6, id: \.self) { k in
                    let rise = (age * 0.6 + Double(k) / 6).truncatingRemainder(dividingBy: 1)
                    Text("💛").font(.system(size: 22 + CGFloat(k % 3) * 6))
                        .position(x: tank.midX - 160 + CGFloat(k) * 64 + CGFloat(sin(age * 2 + Double(k))) * 10,
                                  y: tank.minY - 10 - CGFloat(rise) * 160)
                        .opacity(appear * (1 - rise))
                }
            }
        }
        .frame(width: Theme.designSize.width, height: Theme.designSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

/// The glass with Bubbles, tipping into the tank.
/// 1. The glass glides over the tank and tips (first 60%).
/// 2. Only once it's tipped, Bubbles slides out of the rim and drops in a
///    soft curve into the water (last 55%).
private struct PouringGlass: View {
    let tank: CGRect
    let pour: Double
    let time: Double

    private static func smooth(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        return c * c * (3 - 2 * c)
    }

    private var tip: Double { Self.smooth(pour / 0.6) }
    private var drop: Double { Self.smooth((pour - 0.45) / 0.55) }
    private var angle: Double { -105 * tip }

    private var cup: CGPoint {
        let start = CGPoint(x: tank.maxX - 20, y: tank.minY - 70)
        let over = CGPoint(x: tank.midX + tank.width * 0.16, y: tank.minY - 56)
        return CGPoint(x: start.x + (over.x - start.x) * tip,
                       y: start.y + (over.y - start.y) * tip - 18 * sin(.pi * tip))
    }

    /// The glass's mouth (top middle), turned with the glass.
    private var mouth: CGPoint {
        let a = angle * .pi / 180
        return CGPoint(x: cup.x + 38 * sin(a), y: cup.y - 38 * cos(a))
    }

    private var fishPoint: CGPoint {
        if drop > 0 {
            let water = CGPoint(x: tank.midX, y: tank.midY)
            return CGPoint(x: mouth.x + (water.x - mouth.x) * drop,
                           y: mouth.y + (water.y - mouth.y) * drop - 50 * sin(.pi * drop))
        }
        let inCup = CGPoint(x: cup.x, y: cup.y - 6)
        return CGPoint(x: inCup.x + (mouth.x - inCup.x) * tip * 0.5,
                       y: inCup.y + (mouth.y - inCup.y) * tip * 0.5)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            BubblesFishView(paint: FishPaint(), scale: 0.3, time: time)
                .rotationEffect(.degrees(drop > 0 ? -20 * (1 - drop) : angle * 0.2))
                .scaleEffect(1 + drop * 0.6)
                .position(fishPoint)
            ZStack {
                CupOutline().fill(Theme.paleWater.opacity(0.55))
                CupOutline().stroke(Theme.ink, lineWidth: 4)
            }
            .frame(width: 80, height: 76)
            .rotationEffect(.degrees(angle))
            .position(cup)
            .opacity(1 - max(0, (pour - 0.85) / 0.15) * 0.6)
        }
    }
}

/// Turn a tap like a real one: twist it round with a finger (a quick tap works too).
private struct TwistToTurn: ViewModifier {
    var enabled: Bool
    @Binding var drag: Double
    var onTurn: () -> Void

    func body(content: Content) -> some View {
        content
            .onTapGesture { if enabled { onTurn() } }
            .gesture(Self.gesture(enabled: enabled, drag: $drag, onTurn: onTurn))
    }

    static func gesture(enabled: Bool, drag: Binding<Double>, onTurn: @escaping () -> Void) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard enabled else { return }
                // Sideways or round: the handle follows the finger.
                drag.wrappedValue = max(-100, min(100, Double(value.translation.width - value.translation.height * 0.6)))
            }
            .onEnded { value in
                guard enabled else { return }
                let twist = value.translation.width - value.translation.height * 0.6
                withAnimation(.spring(duration: 0.3)) { drag.wrappedValue = 0 }
                if abs(twist) > 20 { onTurn() }
            }
    }
}

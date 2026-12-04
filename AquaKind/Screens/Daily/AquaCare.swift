import SwiftUI

/// Aqua Care, done the way a real fish-keeper does it, with your fish
/// swimming around and chatting while you work.
///
/// Every day:
///   • Glass: scrub with the soapy sponge (rub, don't tap!), then wipe the
///     soap off with the wiper.
///   • Sand: a real gravel siphon. Squeeze the pump to start the water
///     flowing, then move the tube over the dirt to suck it into the bucket.
///   • Net: scoop out food nobody ate.
/// Every week (Tank Day):
///   • Fresh water: siphon out a quarter of the water, get new water ready
///     (conditioner drops, the right temperature), and pour it in.
///   • Algae: scrape the green fuzz off the glass with the algae scraper.
///
/// Tools are real things you pick up: the sponge waits in the soap bucket,
/// the wiper and the scraper lie in the tray. A hand shows each step.
///
/// Today's missions live here too (the "Today" bubble on top of the jobs):
/// they're only caring jobs and food, so they have no screen of their own.
struct AquaCareView: View {
    var onGo: (HomeScreen?) -> Void
    /// Open straight on today's missions (after the home tour, the welcome card).
    var startOnToday = false

    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss

    enum Tool: String, CaseIterable, Identifiable {
        case glass, sand, net, water, algae
        var id: String { rawValue }

        var title: String {
            switch self {
            case .glass: "Glass"
            case .sand: "Sand"
            case .net: "Net"
            case .water: "Fresh water"
            case .algae: "Algae"
            }
        }

        var systemImage: String {
            switch self {
            case .glass: "sparkles"
            case .sand: "arrow.up.bin.fill"
            case .net: "circle.hexagongrid.fill"
            case .water: "drop.fill"
            case .algae: "leaf.fill"
            }
        }

        /// Each job's own colour, so it's known by its look.
        var tint: Color {
            switch self {
            case .glass: Color(hex: 0x3FA9F5)
            case .sand: Color(hex: 0xF5A623)
            case .net: Color(hex: 0xF0506E)
            case .water: Color(hex: 0x4FC3D9)
            case .algae: Color(hex: 0x4CC15A)
            }
        }

        var weekly: Bool { self == .water || self == .algae }
    }

    enum GlassStage { case soap, wipe }
    enum WaterStep: Int { case drain = 1, prepare, pour }

    @State private var tool = Tool.glass
    @State private var banner: (title: String, fact: String, reward: Int)?
    @State private var lockedNote: String?
    /// Today's missions, over the tank.
    @State private var showToday = false

    // Glass and algae
    @State private var grime = Grime()
    @State private var algae = Grime()
    @State private var glassStage = GlassStage.soap
    @State private var lastDrag: CGPoint?
    @State private var pointer: CGPoint?
    /// The tool in the child's hand (nil = still in the tray), and where it is.
    enum CareTool { case sponge, wiper, scraper }
    @State private var holding: CareTool?
    @State private var toolSpot: CGPoint?
    /// A little break after soaping, before the wiper comes out.
    @State private var restUntil = Date.distantPast
    @State private var lastScrubAt = Date.distantPast
    @State private var dragStartPoint: CGPoint?
    @State private var dragMoved: CGFloat = 0
    @State private var tankSize: CGSize = .zero
    /// The new water: -1 too cold, 0 just right, 1 too warm (the fish feel it).
    @State private var heat = 0

    // Sand siphon
    @State private var waste: [WasteDot] = []
    @State private var vacX: CGFloat = 0.5
    @State private var pumps = 0
    @State private var flowing = false
    @State private var bucket: Double = 0

    // Water change
    @State private var waterStep = WaterStep.drain
    @State private var level: Double = 1
    @State private var draining = false
    @State private var drops = 0
    @State private var temperature: Double = 0.2
    @State private var pouring = false
    @State private var waterHint = ""

    // The fish
    @State private var fish = CareFish()
    @State private var lastTick = Date.now

    // Each job has its own feel: soft ticks for scrubbing and sucking up dirt,
    // firm squeezes for the pump and scraper, a cheer when a job is done.
    @State private var softTick = 0
    @State private var firmTick = 0
    @State private var doneTick = 0
    @State private var lastFeel = Date.distantPast

    // The net: where it is (in the "care" space), which floating bits it holds,
    // and where the tank and the bin are, so it can scoop and tip.
    @State private var netPoint: CGPoint?
    @State private var netTaken: Set<Int> = []
    @State private var tankFrame: CGRect = .zero
    @State private var binFrame: CGRect = .zero
    @State private var binLoad = 0
    /// Each job's own first-time tips wait until the Aqua Care ones are seen.
    @AppStorage(FeatureIntro.care.key) private var careTipsSeen = false

    var body: some View {
        DailyScaffold(title: "Aqua Care", subtitle: subtitle, room: true) {
            VStack(alignment: .leading, spacing: 12) {
            // What to do today, on top: Food and today's jobs as round buttons.
            todoRow
                .guideTarget("careTodo")
            // Jobs down the side, so the aquarium gets most of the screen.
            // No side bar: the aquarium gets the room. One "Jobs" button switches job.
            HStack(alignment: .top, spacing: 14) {
                // Every job in one column, beside the aquarium (never over it).
                jobsColumn
                    .guideTarget("careJobs")
                ZStack {
                    HStack(spacing: 16) {
                        tankArea
                            .guideTarget("careTank")
                        if tool == .sand || tool == .water || tool == .net {
                            sidePanel.frame(width: 200)
                        }
                    }
                    if tool == .net { netLayer }
                    if let banner, !showToday {
                        DoneBanner(title: banner.title, fact: banner.fact, reward: banner.reward,
                                   actions: [("Today's jobs", { openToday() }), (nextLabel, next)])
                            .frame(maxWidth: 560)
                    }
                    if showToday {
                        TodayMissionsPanel(onMission: goTo, onClose: closeToday)
                            .padding(.horizontal, 8)
                            .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }
                }
                .coordinateSpace(name: "care")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            }
        }
        .handHint(banner == nil && !showToday ? hint : nil)
        .onChange(of: temperature) { _, _ in feelTemperature() }
        .onAppear {
            setUp()
            if startOnToday { showToday = true }
        }
        .featureIntro(current: careTipsSeen ? (showToday ? .missions : jobTips) : nil)
        .animation(.spring(duration: 0.35), value: showToday)
        .animation(.spring(duration: 0.4), value: banner?.title)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: softTick)
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.9), trigger: firmTick)
        .sensoryFeedback(.success, trigger: doneTick)
    }

    /// The open job's step-by-step tips (shown the first time it's opened).
    private var jobTips: FeatureIntro {
        switch tool {
        case .glass: .careGlass
        case .sand: .careSand
        case .net: .careNet
        case .water: .careWater
        case .algae: .careAlgae
        }
    }

    private var subtitle: String {
        let word = game.cleanLevel() >= 0.6 ? "Clear" : game.cleanLevel() >= 0.3 ? "A bit cloudy" : "Cloudy"
        return "Water: \(word) · Tank Day \(game.waterChangeDue || game.algaeDue ? "is today!" : "in \(daysToTankDay) days")"
    }

    private var daysToTankDay: Int {
        let lasts = [game.data.lastWaterChange, game.data.lastAlgaeClean].compactMap { $0 }
        guard let oldest = lasts.min() else { return 0 }
        let left = GameRules.tankDayEvery - Date.now.timeIntervalSince(oldest)
        return max(0, Int(ceil(left / 86_400)))
    }

    // MARK: To do (Food and today's missions, moved here from Home)

    /// Done, still to do, or not open yet (dinner in the morning).
    private enum TodoState {
        case done, todo, later

        var fill: Color {
            switch self {
            case .done: Theme.leaf
            case .todo: Theme.alertRed
            case .later: Color(hex: 0xB8C2CC)
            }
        }

        var spoken: String {
            switch self {
            case .done: "done"
            case .todo: "to do"
            case .later: "not yet"
            }
        }
    }

    /// One row of round buttons: Food first, then each of today's jobs.
    /// Green = done, red = still to do, grey = not open yet. Tap one to do it.
    private var todoRow: some View {
        HStack(spacing: 16) {
            Text("To do").font(Theme.font(24))
            todoButton("Food", symbol: "takeoutbag.and.cup.and.straw.fill",
                       state: game.isHungry() ? .todo : .done) { onGo(.feed) }
            ForEach(game.todayMissions()) { mission in
                todoButton(shortTitle(mission), symbol: mission.systemImage, state: todoState(mission)) {
                    tapTodo(mission)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func todoButton(_ title: String, symbol: String, state: TodoState,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(Circle().fill(state.fill))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                    .background(Circle().fill(Theme.ink).offset(y: 4))
                    .overlay(alignment: .topTrailing) {
                        if state == .done {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white, Theme.leafDark)
                                .offset(x: 4, y: -4)
                        }
                    }
                Text(title)
                    .font(Theme.font(14, .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(state.spoken)")
    }

    private func shortTitle(_ mission: Mission) -> String {
        switch mission {
        case .breakfast: "Breakfast"
        case .wipeGlass: "Glass"
        case .cleanSand: "Sand"
        case .play: "Play"
        case .dinner: "Dinner"
        }
    }

    private func todoState(_ mission: Mission) -> TodoState {
        if game.isDone(mission) { return .done }
        switch mission {
        case .breakfast: return game.currentMeal() == .breakfast ? .todo : .later
        case .dinner: return game.currentMeal() == .dinner ? .todo : .later
        default: return .todo
        }
    }

    private func tapTodo(_ mission: Mission) {
        switch todoState(mission) {
        case .later where mission == .dinner:
            say("Dinner opens at \(GameRules.clockText(GameRules.dinnerStart)).")
        case .later:
            say("Breakfast is over for today. See you at dinner!")
        default:
            goTo(mission)
        }
    }

    // MARK: Today's missions

    private func openToday() {
        SoundPlayer.shared.play(.bubble, volume: 0.4)
        banner = nil
        showToday = true
    }

    private func closeToday() {
        showToday = false
    }

    /// "Go" on a mission: cleaning jobs open right here, meals and play are on the tank.
    private func goTo(_ mission: Mission) {
        switch mission {
        case .wipeGlass:
            showToday = false
            select(.glass)
        case .cleanSand:
            showToday = false
            select(.sand)
        case .breakfast, .dinner: onGo(.feed)
        case .play: onGo(nil)
        }
    }

    // MARK: Tools

    /// Switch to a job.
    private func select(_ t: Tool) {
        lockedNote = nil
        banner = nil
        showToday = false
        holding = nil
        toolSpot = nil
        tool = t
        // Already done: say so, and when to come back.
        if jobDone(t), let next = nextTime(t) {
            say("\(intro(for: t)) Done for now. \(next)!")
        } else {
            say(intro(for: t))
        }
    }

    /// A toy, not a menu: one glossy bubble shows the job you're on (its
    /// picture). Tap it and every job pops out as a picture bubble; a tick
    /// on the ones you've done, a lock on Tank Day ones not open yet.
    /// All the jobs, one under another, each with its name. The one you're
    /// on is big with a yellow ring; a ✓ shows on the ones done today; Tank
    /// Day jobs show a lock until they open.
    private var jobsColumn: some View {
        VStack(spacing: 10) {
            // Today's missions, on top of the jobs (a number = how many are left).
            let left = game.missionsLeft().count
            GlossyCircleButton(symbol: "checklist", tint: Color(hex: 0xF5B83D), size: showToday ? 60 : 52,
                               caption: "Today", isSelected: showToday, label: "Today's jobs") {
                showToday ? closeToday() : openToday()
            }
            .overlay(alignment: .topTrailing) {
                if left > 0 {
                    Text("\(left)")
                        .font(Theme.font(14, .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Theme.alertRed))
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        .offset(x: 4, y: -4)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white, Theme.leaf)
                        .offset(x: 4, y: -4)
                }
            }
            .guideTarget("careToday")
            Rectangle().fill(.white.opacity(0.35)).frame(width: 60, height: 2)
            ForEach(Tool.allCases) { t in
                VStack(spacing: 3) {
                    jobBubble(t, size: t == tool ? 60 : 52, selected: t == tool, caption: t.title) {
                        select(t)
                    }
                    // A ✓ means done: say when it needs doing again.
                    if jobDone(t), let next = nextTime(t) {
                        Text(next)
                            .font(Theme.font(12, .heavy))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.mint))
                    }
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .frame(width: 104)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.ink.opacity(0.55)))
        .animation(.spring(duration: 0.3), value: tool)
    }

    private func jobBubble(_ t: Tool, size: CGFloat, selected: Bool, caption: String? = nil, action: @escaping () -> Void) -> some View {
        return GlossyCircleButton(symbol: t.systemImage, tint: t.tint,
                                  size: size, caption: caption, isSelected: selected, label: t.title, action: action)
            .overlay(alignment: .topTrailing) {
                if jobDone(t) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white, Theme.leaf)
                        .offset(x: 4, y: -4)
                }
            }
    }

    /// When a done job needs doing again (shown under its ✓).
    private func nextTime(_ t: Tool) -> String? {
        switch t {
        case .glass, .sand: return "Again tomorrow"
        case .net: return "After a meal"
        case .water: return weeklyNext(game.data.lastWaterChange)
        case .algae: return weeklyNext(game.data.lastAlgaeClean)
        }
    }

    private func weeklyNext(_ last: Date?) -> String {
        guard let last else { return "Next Tank Day" }
        let left = GameRules.tankDayEvery - Date.now.timeIntervalSince(last)
        let days = max(1, Int(ceil(left / 86_400)))
        return days == 1 ? "Again tomorrow" : "Again in \(days) days"
    }

    private func jobDone(_ t: Tool) -> Bool {
        switch t {
        case .glass: game.isClean(.wipeGlass)
        case .sand: game.isClean(.cleanSand)
        case .net: game.today().leftovers == 0
        case .water: !game.waterChangeDue
        case .algae: !game.algaeDue
        }
    }

    private func status(of t: Tool) -> String {
        switch t {
        case .glass:
            if game.isClean(.wipeGlass) { return "sparkling" }
            return glassStage == .soap ? "1. soap · \(Int(grime.dirtLeft * 100))% dirty" : "2. wipe the soap"
        case .sand:
            if game.isClean(.cleanSand) { return "clean" }
            return "\(waste.filter { $0.sucked == nil }.count) dirt left"
        case .net:
            let left = game.today().leftovers
            return left == 0 ? "no leftovers" : "\(left) leftover\(left == 1 ? "" : "s")"
        case .water:
            return game.waterChangeDue ? "step \(waterStep.rawValue) of 3" : "done this week"
        case .algae:
            return game.algaeDue ? "\(Int(algae.dirtLeft * 100))% green" : "done this week"
        }
    }

    private func intro(for t: Tool) -> String {
        switch t {
        case .glass: game.isClean(.wipeGlass) ? "I can see you so clearly!" : "Rub the soapy sponge round and round!"
        case .sand: game.isClean(.cleanSand) ? "The sand is so clean!" : "Squeeze the pump to start the siphon!"
        case .net: "Any food nobody ate? Scoop it out!"
        case .water: game.waterChangeDue ? "Tank Day! Only change a little water, not all of it." : "Fresh water this week. Thank you!"
        case .algae: game.algaeDue ? "Green fuzz! Pick up the scraper and scrape it off." : "No algae this week!"
        }
    }

    // MARK: The tank

    /// A real aquarium: lid with its light on top, the tank, a wooden stand.
    private var tankArea: some View {
        GeometryReader { geo in
            let extra: CGFloat = 28 + 48
            let width = min(geo.size.width - 30, (geo.size.height - extra) * 1194 / 720)
            let height = width * 720 / 1194
            TimelineView(.animation) { timeline in
                let now = timeline.date
                VStack(spacing: 0) {
                    AquariumLid(width: width + 18)
                    tankWindow(now: now)
                        .frame(width: width, height: height)
                        .overlay(alignment: .top) { instructionBanner.padding(.top, 20).padding(.horizontal, 20) }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("care")) } action: { tankFrame = $0 }
                    AquariumStand(width: width + 40)
                }
                .position(x: geo.size.width / 2, y: (height + extra) / 2)
                .onChange(of: now) { _, n in tick(n) }
            }
        }
    }

    private func tankWindow(now: Date) -> some View {
        let cloudy = tool == .water && waterStep != .pour ? max(0.25, 1 - game.cleanLevel()) : 1 - game.cleanLevel()
        return WaterWindow(cloudy: cloudy, sand: game.data.tankLook.sand.color,
                           time: now.timeIntervalSinceReferenceDate,
                           decor: game.data.decor, plants: game.data.plants.filter(\.isInTank),
                           rock: game.data.tankLook.starterRock) { size in
            ZStack {
                // Water level (it goes down when you siphon water out)
                if level < 0.999 {
                    Rectangle().fill(Color.white.opacity(0.85))
                        .frame(height: size.height * (1 - level) * 0.9)
                        .frame(maxHeight: .infinity, alignment: .top)
                    Rectangle().fill(.white).frame(height: 3)
                        .position(x: size.width / 2, y: size.height * (1 - level) * 0.9)
                }
                if tool == .water && waterStep == .drain {
                    // "Stop here": only a quarter of the water.
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: size.height * 0.25 * 0.9))
                        p.addLine(to: CGPoint(x: size.width, y: size.height * 0.25 * 0.9))
                    }
                    .stroke(Theme.alertRed, style: StrokeStyle(lineWidth: 3, dash: [12, 8]))
                    Text("Stop here").font(Theme.font(15, .bold)).foregroundStyle(Theme.alertRed)
                        .position(x: size.width - 70, y: size.height * 0.225 * 0.9 - 6)
                }

                // Dirt on the sand
                ForEach(waste) { dot in
                    let p = dotPoint(dot, size: size, now: now)
                    Circle().fill(Color(hex: 0x6B4A2B))
                        .overlay(Circle().strokeBorder(Theme.ink.opacity(0.6), lineWidth: 1.5))
                        .frame(width: dot.size, height: dot.size)
                        .position(p)
                        .opacity(dot.sucked.map { now.timeIntervalSince($0) < 0.7 ? 1 : 0 } ?? 1)
                }
                // Leftover food floating at the top
                ForEach(0..<game.today().leftovers, id: \.self) { i in
                    let p = Self.leftoverSpot(i)
                    Circle().fill(Theme.coral).overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                        .frame(width: 18, height: 18)
                        .position(x: p.x * size.width, y: p.y * size.height + CGFloat(sin(now.timeIntervalSinceReferenceDate * 2 + Double(i))) * 4)
                        .opacity(netTaken.contains(i) ? 0 : 1)
                        .allowsHitTesting(false)
                }

                // Your fish, swimming around and watching you work
                ForEach(Array(game.fishInTank.prefix(3).enumerated()), id: \.element.id) { i, f in
                    if i < fish.spots.count {
                        let s = fish.spots[i]
                        let feel = tool == .water && waterStep == .prepare ? heat : 0
                        let t = now.timeIntervalSinceReferenceDate
                        FishPortrait(fish: f, width: 120)
                            .scaleEffect(x: s.left ? -1 : 1)
                            // Too cold: they shiver and go blue. Too warm: pink and puffing.
                            .colorMultiply(feel < 0 ? Color(hex: 0xB8D8FF) : feel > 0 ? Color(hex: 0xFFC2B0) : .white)
                            .scaleEffect(feel > 0 ? 1 + 0.05 * sin(t * 9) : 1)
                            .rotationEffect(.degrees(sin(t * 3 + Double(i)) * 4))
                            .offset(x: feel < 0 ? sin(t * 48 + Double(i)) * 3 : 0)
                            .position(x: s.x * size.width, y: s.y * size.height)
                    }
                }
                if let line = fish.line, line.until > now, line.index < fish.spots.count {
                    let s = fish.spots[line.index]
                    SpeechBubble(text: line.text, fontSize: 17)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 300)
                        .position(x: min(size.width - 160, max(160, s.x * size.width)), y: max(50, s.y * size.height - 80))
                }

                // Glass grime and algae, on top (they're on the glass)
                GrimeCanvas(grime: grime, color: Color(hex: 0x8A7A4A), foam: true)
                    .allowsHitTesting(false)
                if tool == .algae || game.algaeDue {
                    GrimeCanvas(grime: algae, color: Color(hex: 0x4E9A3A), foam: false)
                        .allowsHitTesting(false)
                }

                // The gravel siphon
                if tool == .sand || (tool == .water && waterStep == .drain) {
                    SiphonTube(x: tool == .sand ? vacX : 0.85, flowing: flowing || draining, now: now)
                        .allowsHitTesting(false)
                }

                // The tray: the sponge in its soap bucket, the wiper, the scraper.
                if let need = neededTool, holding == nil {
                    CareTray(tool: need, resting: now < restUntil)
                        .frame(width: 130, height: 110)
                        .guideTarget("careTrayItem")
                        .position(Self.trayPoint(in: size))
                        .allowsHitTesting(false)
                }
                // The tool in your hand: always visible, just above your finger.
                if let holding, let spot = toolSpot {
                    CareToolView(tool: holding, soapy: holding == .sponge)
                        .position(spot)
                        .allowsHitTesting(false)
                }
                if now < restUntil {
                    Text("Great scrubbing! ✨")
                        .font(Theme.font(26))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(.white.opacity(0.9)))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                        .position(x: size.width / 2, y: size.height * 0.45)
                        .transition(.scale.combined(with: .opacity))
                        .allowsHitTesting(false)
                }

                if tool == .water && waterStep == .pour && pouring {
                    Text("🫗").font(.system(size: 80)).rotationEffect(.degrees(-30))
                        .position(x: size.width * 0.5, y: 40)
                    Rectangle().fill(Color.white.opacity(0.6)).frame(width: 14, height: size.height * (1 - level) * 0.9 + 40)
                        .position(x: size.width * 0.5 - 20, y: (size.height * (1 - level) * 0.9 + 40) / 2 + 40)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .guideTarget("careTank")
            .gesture(dragGesture(size: size))
        }
    }

    /// What to do now, at the top where it's seen (the guide says it).
    private var instructionBanner: some View {
        TimelineView(.animation) { timeline in
            // A small pill floating at the top of the tank: the guide's face and one short line.
            HStack(spacing: 6) {
                GuideCharacterView(kind: GuideKind(rawValue: UserDefaults.standard.string(forKey: GuideSettings.character) ?? "") ?? .turtle,
                                   time: timeline.date.timeIntervalSinceReferenceDate, size: 40)
                Text(instruction)
                    .font(Theme.font(17))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.opacity)
                    .animation(.easeInOut, value: instruction)
            }
            .padding(.leading, 4)
            .padding(.trailing, 16)
            .background(Capsule().fill(Theme.lemon.opacity(0.95)))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
            .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
    }

    private var instruction: String {
        switch tool {
        case .glass:
            if game.isClean(.wipeGlass) { return "The glass is sparkling!" }
            if Date.now < restUntil { return "All soapy! Take a little break…" }
            if glassStage == .soap {
                return holding == nil ? "Step 1: pick up the sponge from the soap bucket" : "Rub the soapy sponge over the dirt"
            }
            return holding == nil ? "Step 2: pick up the wiper" : "Wipe all the soap away with the wiper"
        case .sand:
            if game.isClean(.cleanSand) { return "The sand is clean!" }
            return flowing ? "Move the tube over the dirt to suck it up" : "Squeeze the pump 3 times to start the water flowing"
        case .net:
            if game.today().leftovers == 0 { return "No leftover food. Well fed!" }
            return netTaken.isEmpty ? "Grab the net and scoop the floating food" : "Now tip it into the bin!"
        case .water:
            if !game.waterChangeDue { return "Fresh water this week! Next Tank Day soon." }
            switch waterStep {
            case .drain: return waterHint.isEmpty ? "Pump to start, then press Stop at the red line" : waterHint
            case .prepare: return "Get the new water ready: drops, then the right temperature"
            case .pour: return "Hold the jug button to pour the fresh water in"
            }
        case .algae:
            guard game.algaeDue else { return "No algae this week!" }
            return holding == nil ? "Pick up the algae scraper from the tray" : "Scrape the green fuzz off the glass"
        }
    }

    // MARK: Touch

    private func dragGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let p = value.location
                pointer = p
                tankSize = size
                if dragStartPoint == nil { dragStartPoint = p; dragMoved = 0 }
                dragMoved = max(dragMoved, hypot(value.translation.width, value.translation.height))
                fish.lastPointer = CGPoint(x: p.x / size.width, y: p.y / size.height)
                switch tool {
                case .glass, .algae:
                    guard Date.now >= restUntil, let need = neededTool else { break }
                    if holding == nil {
                        // Pick the tool up from the tray first.
                        let tray = Self.trayPoint(in: size)
                        guard hypot(p.x - tray.x, p.y - tray.y) < 95 else {
                            if dragMoved > 12 { sayOnce(pickUpLine(need)) }
                            break
                        }
                        holding = need
                        SoundPlayer.shared.play(.bubble, volume: 0.35)
                        firmTick += 1
                        if need == .sponge { say("Dipped in soap! Now rub it over the dirt.") }
                    }
                    // The tool sits just above the finger, so you can see it.
                    let spot = CGPoint(x: p.x - 10, y: p.y - 46)
                    toolSpot = spot
                    let moved = lastDrag.map { hypot(spot.x - $0.x, spot.y - $0.y) } ?? 0
                    lastDrag = spot
                    scrub(at: spot, moved: moved, size: size)
                case .sand:
                    vacX = min(0.92, max(0.08, p.x / size.width))
                    if !flowing, !game.isClean(.cleanSand), waste.contains(where: { abs($0.x - vacX) < 0.06 }) {
                        sayOnce("Squeeze the pump first, then the water carries the dirt away!")
                    }
                default: break
                }
            }
            .onEnded { _ in
                // A tap (not a rub) on food or dirt tells you what it is.
                if let start = dragStartPoint, dragMoved < 8 { tapped(at: start, size: size) }
                dragStartPoint = nil
                lastDrag = nil
                pointer = nil
                fish.lastPointer = nil
            }
    }

    private func scrub(at p: CGPoint, moved: CGFloat, size: CGSize) {
        guard moved > 0 else { return }
        lastScrubAt = .now
        feelScrub()
        let amount = Double(moved / (size.width * 0.12))
        let n = CGPoint(x: p.x / size.width, y: p.y / size.height)
        if tool == .algae {
            guard game.algaeDue else { return }
            algae.scrub(at: n, aspect: size.width / size.height, amount: amount, makeFoam: false)
            if algae.dirtLeft < 0.03 { finishAlgae() }
            return
        }
        guard !game.isClean(.wipeGlass) else { return }
        switch glassStage {
        case .soap:
            grime.scrub(at: n, aspect: size.width / size.height, amount: amount, makeFoam: true)
            if grime.dirtLeft < 0.03 {
                // Put the sponge down, a little break, then the wiper comes out.
                glassStage = .wipe
                holding = nil
                toolSpot = nil
                withAnimation(.spring(duration: 0.4)) { restUntil = .now.addingTimeInterval(2.4) }
                say("All soapy! Put the sponge back. Next: the wiper.")
                doneTick += 1
            }
        case .wipe:
            grime.wipe(at: n, aspect: size.width / size.height, amount: amount * 1.4)
            if grime.foamLeft < 0.03 { finishGlass() }
        }
    }

    /// Scrubbing feels different for each job: the sponge squeaks on the
    /// glass with soft ticks, the algae scraper grinds with firm ones.
    private func feelScrub() {
        let now = Date.now
        if now.timeIntervalSince(lastFeel) > (tool == .algae ? 0.16 : 0.1) {
            lastFeel = now
            if tool == .algae { firmTick += 1 } else { softTick += 1 }
        }
        // (No repeating sound while rubbing: it got annoying. The haptics are enough.)
    }

    // MARK: Tools you pick up, and the hand that shows each step

    /// The tool this job needs now (nil when the job has no tool or is done).
    private var neededTool: CareTool? {
        switch tool {
        case .glass: game.isClean(.wipeGlass) ? nil : (glassStage == .soap ? .sponge : .wiper)
        case .algae: game.algaeDue ? .scraper : nil
        default: nil
        }
    }

    /// Where the tray sits: bottom right of the tank.
    static func trayPoint(in size: CGSize) -> CGPoint {
        CGPoint(x: size.width - 86, y: size.height * 0.74)
    }

    private func pickUpLine(_ t: CareTool) -> String {
        switch t {
        case .sponge: "First pick up the sponge from the soap bucket!"
        case .wiper: "Pick up the wiper from the tray!"
        case .scraper: "Pick up the scraper from the tray!"
        }
    }

    /// What the hand shows right now.
    private var hint: HandHint? {
        let now = Date.now
        switch tool {
        case .glass, .algae:
            guard now >= restUntil, neededTool != nil else { return nil }
            if holding == nil {
                return .drag("careTrayItem", .center, "careTank", UnitPoint(x: 0.42, y: 0.4))
            }
            // Stopped rubbing for a while: show how again.
            return now.timeIntervalSince(lastScrubAt) > 3
                ? .swipe("careTank", UnitPoint(x: 0.3, y: 0.42), UnitPoint(x: 0.62, y: 0.42)) : nil
        case .sand:
            guard !game.isClean(.cleanSand) else { return nil }
            return flowing ? .swipe("careTank", UnitPoint(x: 0.15, y: 0.84), UnitPoint(x: 0.85, y: 0.84)) : .tap("carePump")
        case .net:
            guard game.today().leftovers > 0 else { return nil }
            return netTaken.isEmpty
                ? .drag("careTank", UnitPoint(x: 0.92, y: 0.2), "careTank", UnitPoint(x: 0.45, y: 0.15))
                : .drag("careTank", UnitPoint(x: 0.6, y: 0.2), "careBin", UnitPoint(x: 0.5, y: 0.5))
        case .water:
            guard game.waterChangeDue else { return nil }
            switch waterStep {
            case .drain:
                if !draining { return pumps < 3 ? .tap("carePump") : nil }
                return level <= 0.78 ? .tap("careStop") : nil
            case .prepare:
                if drops < 3 { return .tap("careDrops") }
                if !temperatureOK { return .tap(temperature < 0.45 ? "careWarm" : "careCool") }
                return .tap("careReady")
            case .pour:
                return pouring ? nil : .tap("carePour")
            }
        }
    }

    /// A tap on floating food or dirt on the sand: say what it is, and go to that job.
    private func tapped(at p: CGPoint, size: CGSize) {
        guard size.width > 0 else { return }
        for i in 0..<game.today().leftovers where !netTaken.contains(i) {
            let s = Self.leftoverSpot(i)
            if hypot(s.x * size.width - p.x, s.y * size.height - p.y) < 34 {
                if tool == .net { say("Grab the net and scoop me up!") } else {
                    select(.net)
                    say("That's leftover food nobody ate. Let's scoop it out with the net!")
                }
                return
            }
        }
        for dot in waste where dot.sucked == nil {
            if hypot(dot.x * size.width - p.x, dot.y * size.height - p.y) < 30 {
                if tool == .sand { say("Squeeze the pump, then move the tube over the dirt!") } else {
                    select(.sand)
                    say("That's dirt in the sand. The siphon sucks it up!")
                }
                return
            }
        }
    }

    /// The new water's temperature: the fish say how it would feel.
    private func feelTemperature() {
        guard tool == .water, waterStep == .prepare else { return }
        let h = temperature < 0.45 ? -1 : (temperature > 0.62 ? 1 : 0)
        guard h != heat else { return }
        heat = h
        switch h {
        case -1: say("Brrr! That water is too cold for us! We'd shiver.")
        case 1: say("Phew, too hot! Warm water makes us puff and gasp.")
        default: say("Ahh, just right, the same as our tank!")
        }
    }

    // MARK: The net: scoop the floating food, tip it in the bin

    /// Where leftover food floats (0…1 of the tank).
    static func leftoverSpot(_ i: Int) -> CGPoint {
        CGPoint(x: [0.3, 0.5, 0.7, 0.4, 0.6, 0.2][i % 6], y: [0.12, 0.16, 0.1, 0.2, 0.22, 0.18][i % 6])
    }

    /// The fish net, drawn over the tank and the bin. Drag it through the
    /// water to catch the food, then over the bin to tip it out.
    private var netLayer: some View {
        TimelineView(.animation) { timeline in
            let rest = CGPoint(x: tankFrame.maxX - 80, y: tankFrame.minY + 110)
            let p = netPoint ?? rest
            FishNet(load: netTaken.count, time: timeline.date.timeIntervalSinceReferenceDate,
                    tipping: binFrame.insetBy(dx: -20, dy: -20).contains(p))
                .frame(width: 150, height: 170)
                .contentShape(Rectangle())
                .position(x: p.x + 30, y: p.y - 40)   // the hoop sits at the finger
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .named("care"))
                        .onChanged { moveNet(to: $0.location) }
                        .onEnded { _ in releaseNet() }
                )
                .opacity(tankFrame == .zero ? 0 : 1)
                .accessibilityLabel("Fish net")
                .accessibilityHint("Drag through the water to catch food, then to the bin")
        }
    }

    private func moveNet(to point: CGPoint) {
        netPoint = point
        // Catch any floating food the hoop passes.
        if tankFrame.contains(point) {
            for i in 0..<game.today().leftovers where !netTaken.contains(i) {
                let s = Self.leftoverSpot(i)
                let food = CGPoint(x: tankFrame.minX + s.x * tankFrame.width, y: tankFrame.minY + s.y * tankFrame.height)
                if hypot(food.x - point.x, food.y - point.y) < 46 {
                    netTaken.insert(i)
                    softTick += 1
                    SoundPlayer.shared.play(.bubble, volume: 0.5)
                }
            }
        }
        // Over the bin with food in it: tip it out.
        if !netTaken.isEmpty, binFrame.insetBy(dx: -20, dy: -20).contains(point) {
            let n = netTaken.count
            for _ in 0..<n { game.scoopLeftover() }
            netTaken = []
            binLoad += n
            firmTick += 1
            SoundPlayer.shared.play(.whoosh, volume: 0.6)
            say("Into the bin! Thanks for keeping my water clean!")
            checkNet()
        }
    }

    private func releaseNet() {
        withAnimation(.spring(duration: 0.4)) { netPoint = nil }
    }

    private var netBin: some View {
        VStack(spacing: 10) {
            Text("Bin").font(Theme.font(19))
            BinView(load: binLoad)
                .frame(width: 130, height: 150)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("care")) } action: { binFrame = $0 }
                .guideTarget("careBin")
            Image(systemName: "arrow.up")
                .font(.system(size: 24, weight: .heavy))
                .opacity(netTaken.isEmpty ? 0 : 1)
        }
        .foregroundStyle(Theme.ink)
    }

    // MARK: Side panel: the pump, the bucket, the new water

    @ViewBuilder
    private var sidePanel: some View {
        VStack(spacing: 14) {
            if tool == .net {
                netBin
            } else if tool == .sand || (tool == .water && waterStep == .drain) {
                Text("Squeeze pump").font(Theme.font(17))
                PumpBulb(squeezes: pumps) { pump() }
                    .guideTarget("carePump")
                Text(flowing || draining ? "Water flowing ✓" : "\(min(pumps, 3)) / 3 squeezes")
                    .font(Theme.font(14, .bold))
                BucketView(fill: tool == .sand ? bucket : (1 - level) / 0.3, dirty: true)
                if tool == .water && draining {
                    Button("Stop the siphon") { stopDrain() }.buttonStyle(.chunky)
                        .guideTarget("careStop")
                }
            } else if tool == .water && waterStep == .prepare {
                Text("New water").font(Theme.font(19))
                Button {
                    guard drops < 3 else { return }
                    drops += 1
                    SoundPlayer.shared.play(.bubble, volume: 0.6)
                    if drops == 3 { say("Those drops make tap water safe for fish!") }
                } label: {
                    VStack(spacing: 4) {
                        Text("🧴").font(.system(size: 46))
                        Text("Water conditioner\n\(drops) / 3 drops").font(Theme.font(13, .bold)).multilineTextAlignment(.center)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
                .guideTarget("careDrops")
                Thermometer(value: temperature)
                HStack {
                    Button { temperature = max(0, temperature - 0.1) } label: { Image(systemName: "snowflake") }
                        .guideTarget("careCool")
                    Slider(value: $temperature, in: 0...1)
                    Button { temperature = min(1, temperature + 0.1) } label: { Image(systemName: "flame.fill") }
                        .guideTarget("careWarm")
                }
                .tint(temperatureOK ? Theme.leaf : Theme.coral)
                Text(temperatureOK ? "Just like the tank ✓" : (temperature < 0.45 ? "Too cold!" : "Too warm!"))
                    .font(Theme.font(14, .bold))
                Button("Ready!") {
                    waterStep = .pour
                    say("Now pour it in, slowly.")
                }
                .buttonStyle(.chunky)
                .guideTarget("careReady")
                .disabled(drops < 3 || !temperatureOK)
                .opacity(drops < 3 || !temperatureOK ? 0.5 : 1)
            } else if tool == .water && waterStep == .pour {
                Text("🫙").font(.system(size: 70))
                Text("Hold to pour").font(Theme.font(17))
                Text("Pour")
                    .font(Theme.font(24))
                    .frame(width: 160, height: 90)
                    .background(RoundedRectangle(cornerRadius: 22).fill(pouring ? Theme.sunshine : Theme.cream))
                    .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.ink, lineWidth: 3))
                    .guideTarget("carePour")
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if !pouring { pouring = true; SoundPlayer.shared.play(.bubble) } }
                        .onEnded { _ in pouring = false })
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.ink)
        .padding(16)
        .chunkyCard(cornerRadius: 26, shadow: 5)
    }

    private var temperatureOK: Bool { temperature >= 0.45 && temperature <= 0.62 }

    private func pump() {
        SoundPlayer.shared.play(.bubble, volume: 0.5)
        firmTick += 1
        pumps += 1
        guard pumps >= 3 else {
            if pumps == 1 { say("Squeeze again!") }
            return
        }
        if tool == .sand, !flowing, !game.isClean(.cleanSand) {
            flowing = true
            SoundPlayer.shared.play(.whoosh)
            say("Whoosh! It's working! Move the tube over the dirt.")
        } else if tool == .water, waterStep == .drain, !draining {
            draining = true
            SoundPlayer.shared.play(.whoosh)
            say("The old water is going out!")
        }
    }

    private func stopDrain() {
        draining = false
        if level > 0.78 {
            waterHint = "A little more, down to the red line. Squeeze the pump again."
            pumps = 0
            say("Just a bit more!")
        } else {
            waterHint = ""
            waterStep = .prepare
            say("Perfect! Only a quarter. We never take all the water.")
            SoundPlayer.shared.play(.sparkle, volume: 0.6)
        }
    }

    // MARK: Every frame

    private func tick(_ now: Date) {
        let dt = min(0.05, max(0, now.timeIntervalSince(lastTick)))
        lastTick = now
        guard dt > 0 else { return }

        // Siphon sucks up nearby dirt.
        if tool == .sand && flowing {
            for i in waste.indices where waste[i].sucked == nil && abs(waste[i].x - vacX) < 0.06 {
                waste[i].sucked = now
                softTick += 1
                bucket = min(1, bucket + 0.12)
                SoundPlayer.shared.play(.bubble, volume: 0.35)
            }
            if !waste.isEmpty && waste.allSatisfy({ $0.sucked != nil }) && !game.isClean(.cleanSand) {
                flowing = false
                let earned = game.finishSand()
                doneTick += 1
                SoundPlayer.shared.play(.sparkle)
                say("The sand is so clean! Thank you!")
                banner = ("Clean sand!", FishFacts.sand, earned)
            }
        }
        // Water change
        if tool == .water && draining {
            level = max(0.7, level - dt * 0.03)
            if level <= 0.7 {
                draining = false
                waterHint = ""
                waterStep = .prepare
                say("That's enough! Never too much at once.")
            }
        }
        if tool == .water && waterStep == .pour && pouring {
            level = min(1, level + dt * 0.06)
            if now.timeIntervalSince(lastFeel) > 0.2 { lastFeel = now; softTick += 1 }
            if level >= 1 { pouring = false; finishWater() }
        }

        // The fish
        let flee: CGPoint? = (tool == .sand) ? CGPoint(x: vacX, y: 0.75) : nil
        fish.step(dt: dt, count: min(3, game.fishInTank.count), attract: fish.lastPointer, flee: flee, now: now)
    }

    private func dotPoint(_ dot: WasteDot, size: CGSize, now: Date) -> CGPoint {
        let ground = CGPoint(x: dot.x * size.width, y: size.height * dot.y)
        guard let t = dot.sucked else { return ground }
        // Up the tube and away
        let k = min(1, now.timeIntervalSince(t) / 0.7)
        let top = CGPoint(x: vacX * size.width, y: size.height * 0.45)
        return CGPoint(x: ground.x + (top.x - ground.x) * k, y: ground.y + (top.y - ground.y) * k)
    }

    // MARK: Jobs

    private func setUp() {
        let today = game.today()
        grime = Grime.glass(smudges: game.isClean(.wipeGlass) ? 0 : today.smudges)
        algae = game.algaeDue ? Grime.algae() : Grime()
        waste = game.isClean(.cleanSand) ? [] : (0..<(today.waste == 0 ? 0 : max(3, today.waste + 2))).map { i in
            WasteDot(x: [0.12, 0.3, 0.46, 0.62, 0.78, 0.9, 0.22, 0.54, 0.7][i % 9], y: 0.86 + CGFloat(i % 3) * 0.03,
                     size: [22, 18, 26, 20, 16, 24][i % 6])
        }
        fish.reset(count: min(3, game.fishInTank.count))
        // Start on the first job still to do.
        if !game.isClean(.wipeGlass) { tool = .glass }
        else if !game.isClean(.cleanSand) { tool = .sand }
        else if today.leftovers > 0 { tool = .net }
        else if game.waterChangeDue { tool = .water }
        else if game.algaeDue { tool = .algae }
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            say(intro(for: tool))
        }
    }

    private func finishGlass() {
        guard !game.isClean(.wipeGlass) else { return }
        holding = nil
        toolSpot = nil
        let earned = game.finishGlass()
        doneTick += 1
        SoundPlayer.shared.play(.sparkle)
        say("Sparkly! I can see you so clearly now!")
        banner = ("Sparkling glass!", FishFacts.glass, earned)
    }

    private func finishAlgae() {
        guard game.algaeDue else { return }
        holding = nil
        toolSpot = nil
        let earned = game.finishAlgae()
        doneTick += 1
        SoundPlayer.shared.play(.sparkle)
        say("Bye bye, green fuzz!")
        banner = ("No more algae!", "Algae grows with light and leftover food. Scrape it once a week.", earned)
    }

    private func finishWater() {
        let earned = game.finishWaterChange()
        doneTick += 1
        SoundPlayer.shared.play(.yay)
        say("Fresh water! I feel brand new!")
        banner = ("Fresh water!", "Changing a quarter of the water each week keeps fish healthy. Never all at once!", earned)
    }

    private func checkNet() {
        guard game.today().leftovers == 0 else { return }
        doneTick += 1
        banner = ("No more leftovers!", FishFacts.net, 0)
    }

    private func say(_ text: String) { fish.say(text, count: min(3, game.fishInTank.count)) }

    private func sayOnce(_ text: String) {
        if fish.line?.text != text || (fish.line?.until ?? .distantPast) < .now { say(text) }
    }

    /// The next job, or back to the tank when everything is done.
    private var nextLabel: String {
        if !game.isClean(.wipeGlass) { return "Clean the glass" }
        if !game.isClean(.cleanSand) { return "Clean the sand" }
        if game.today().leftovers > 0 { return "Net the food" }
        if game.waterChangeDue { return "Fresh water" }
        if game.algaeDue { return "Scrape algae" }
        return "Back to the tank"
    }

    private func next() {
        banner = nil
        holding = nil
        toolSpot = nil
        if !game.isClean(.wipeGlass) { tool = .glass }
        else if !game.isClean(.cleanSand) { tool = .sand }
        else if game.today().leftovers > 0 { tool = .net }
        else if game.waterChangeDue { tool = .water }
        else if game.algaeDue { tool = .algae }
        else { dismiss() }
        say(intro(for: tool))
    }
}

// MARK: - Dirt on the glass

/// Dirt (or algae) on the glass as a grid you scrub away. Soap turns dirt
/// into foam; the wiper takes the foam away.
struct Grime {
    static let cols = 18, rows = 10
    var dirt = [Double](repeating: 0, count: Grime.cols * Grime.rows)
    var foam = [Double](repeating: 0, count: Grime.cols * Grime.rows)

    var dirtLeft: Double {
        let total = dirt.reduce(0, +)
        return total < 0.001 ? 0 : min(1, total / max(1, Double(dirt.filter { $0 > 0.01 }.count)))
            * (dirt.contains { $0 > 0.05 } ? 1 : 0)
    }
    var foamLeft: Double { foam.contains { $0 > 0.05 } ? foam.reduce(0, +) / Double(max(1, foam.filter { $0 > 0.01 }.count)) : 0 }

    static func glass(smudges: Int) -> Grime {
        var g = Grime()
        let spots: [CGPoint] = [CGPoint(x: 0.22, y: 0.28), CGPoint(x: 0.68, y: 0.22), CGPoint(x: 0.45, y: 0.5),
                                CGPoint(x: 0.8, y: 0.55), CGPoint(x: 0.3, y: 0.66), CGPoint(x: 0.58, y: 0.36)]
        for s in spots.prefix(smudges) { g.paint(at: s, radius: 0.13) }
        return g
    }

    static func algae() -> Grime {
        var g = Grime()
        for s in [CGPoint(x: 0.05, y: 0.15), CGPoint(x: 0.95, y: 0.2), CGPoint(x: 0.08, y: 0.75), CGPoint(x: 0.9, y: 0.72),
                  CGPoint(x: 0.5, y: 0.08)] {
            g.paint(at: s, radius: 0.16)
        }
        return g
    }

    private mutating func paint(at c: CGPoint, radius: CGFloat) {
        for r in 0..<Self.rows {
            for col in 0..<Self.cols {
                let p = CGPoint(x: (CGFloat(col) + 0.5) / CGFloat(Self.cols), y: (CGFloat(r) + 0.5) / CGFloat(Self.rows))
                let d = hypot(p.x - c.x, (p.y - c.y) * 0.6)
                if d < radius { dirt[r * Self.cols + col] = max(dirt[r * Self.cols + col], 1 - Double(d / radius) * 0.5) }
            }
        }
    }

    private func cells(near p: CGPoint, aspect: CGFloat) -> [Int] {
        var out: [Int] = []
        for r in 0..<Self.rows {
            for c in 0..<Self.cols {
                let q = CGPoint(x: (CGFloat(c) + 0.5) / CGFloat(Self.cols), y: (CGFloat(r) + 0.5) / CGFloat(Self.rows))
                if hypot((q.x - p.x) * aspect, q.y - p.y) < 0.13 { out.append(r * Self.cols + c) }
            }
        }
        return out
    }

    mutating func scrub(at p: CGPoint, aspect: CGFloat, amount: Double, makeFoam: Bool) {
        for i in cells(near: p, aspect: aspect) where dirt[i] > 0 {
            let removed = min(dirt[i], amount * 0.5)
            dirt[i] -= removed
            if dirt[i] < 0.04 { dirt[i] = 0 }
            if makeFoam { foam[i] = min(1, foam[i] + removed * 1.5 + 0.2) }
        }
    }

    mutating func wipe(at p: CGPoint, aspect: CGFloat, amount: Double) {
        for i in cells(near: p, aspect: aspect) where foam[i] > 0 {
            foam[i] = max(0, foam[i] - amount)
            if foam[i] < 0.04 { foam[i] = 0 }
        }
    }
}

private struct GrimeCanvas: View {
    let grime: Grime
    let color: Color
    let foam: Bool

    var body: some View {
        Canvas { ctx, size in
            let cw = size.width / CGFloat(Grime.cols), ch = size.height / CGFloat(Grime.rows)
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 9))
                for r in 0..<Grime.rows {
                    for c in 0..<Grime.cols {
                        let d = grime.dirt[r * Grime.cols + c]
                        guard d > 0.01 else { continue }
                        let rect = CGRect(x: CGFloat(c) * cw - cw * 0.3, y: CGFloat(r) * ch - ch * 0.3, width: cw * 1.6, height: ch * 1.6)
                        l.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.7 * d)))
                    }
                }
            }
            guard foam else { return }
            for r in 0..<Grime.rows {
                for c in 0..<Grime.cols {
                    let f = grime.foam[r * Grime.cols + c]
                    guard f > 0.01 else { continue }
                    for k in 0..<4 {
                        let jx = CGFloat((r * 31 + c * 17 + k * 13) % 10) / 10, jy = CGFloat((r * 7 + c * 29 + k * 11) % 10) / 10
                        let rad = (6 + CGFloat(k) * 3) * CGFloat(f)
                        let p = CGPoint(x: (CGFloat(c) + jx) * cw, y: (CGFloat(r) + jy) * ch)
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x - rad, y: p.y - rad, width: rad * 2, height: rad * 2)), with: .color(.white.opacity(0.85 * f)))
                        ctx.stroke(Path(ellipseIn: CGRect(x: p.x - rad, y: p.y - rad, width: rad * 2, height: rad * 2)),
                                   with: .color(Color(hex: 0xBFE6FF).opacity(f)), lineWidth: 1)
                    }
                }
            }
        }
    }
}

// MARK: - The siphon, pump, bucket and thermometer

struct WasteDot: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var sucked: Date?
}

/// A real gravel vacuum: a clear wide tube standing on the sand, and the
/// hose up and out of the tank.
private struct SiphonTube: View {
    var x: CGFloat
    var flowing: Bool
    var now: Date

    var body: some View {
        Canvas { ctx, size in
            let cx = x * size.width
            let bottom = size.height * 0.9
            let tube = CGRect(x: cx - 34, y: bottom - size.height * 0.36, width: 68, height: size.height * 0.36)
            // Clear cylinder
            ctx.fill(Path(roundedRect: tube, cornerRadius: 10), with: .color(.white.opacity(0.28)))
            ctx.stroke(Path(roundedRect: tube, cornerRadius: 10), with: .color(Theme.ink.opacity(0.8)), lineWidth: 3)
            ctx.fill(Path(CGRect(x: tube.minX + 8, y: tube.minY + 6, width: 8, height: tube.height - 12)), with: .color(.white.opacity(0.5)))
            // Swirling sand and water inside when it's working
            if flowing {
                let t = now.timeIntervalSinceReferenceDate
                for i in 0..<10 {
                    let k = CGFloat((t * 1.4 + Double(i) / 10).truncatingRemainder(dividingBy: 1))
                    let p = CGPoint(x: tube.midX + CGFloat(sin(t * 6 + Double(i))) * 18, y: tube.maxY - k * tube.height)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(Theme.sand.opacity(Double(1 - k))))
                }
            }
            // The hose
            var hose = Path()
            hose.move(to: CGPoint(x: tube.midX, y: tube.minY))
            hose.addCurve(to: CGPoint(x: size.width + 10, y: 10), control1: CGPoint(x: tube.midX, y: tube.minY - 120),
                          control2: CGPoint(x: size.width - 60, y: 10))
            ctx.stroke(hose, with: .color(Color(hex: 0x6FA86A)), style: StrokeStyle(lineWidth: 16, lineCap: .round))
            ctx.stroke(hose, with: .color(Theme.ink.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            if flowing {
                ctx.stroke(hose, with: .color(.white.opacity(0.7)),
                           style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [10, 14], dashPhase: CGFloat(-now.timeIntervalSinceReferenceDate * 80)))
            }
        }
    }
}

/// The squeeze bulb on the hose: press it in, let it out. Three squeezes
/// start the water flowing.
private struct PumpBulb: View {
    var squeezes: Int
    var onSqueeze: () -> Void
    @GestureState private var pressed = false

    var body: some View {
        ZStack {
            Capsule().fill(Color(hex: 0x6FA86A)).frame(width: 18, height: 150)
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
            Ellipse()
                .fill(RadialGradient(colors: [Color(hex: 0x9AD38F), Color(hex: 0x3F7F3A)], center: .topLeading, startRadius: 4, endRadius: 80))
                .overlay(Ellipse().strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: pressed ? 110 : 80, height: pressed ? 58 : 100)
            Text(pressed ? "IN" : "squeeze").font(Theme.font(13, .heavy)).foregroundStyle(.white)
        }
        .frame(height: 150)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($pressed) { _, s, _ in s = true }
            .onEnded { _ in onSqueeze() })
        .sensoryFeedback(.impact(weight: .medium), trigger: squeezes)
        .animation(.spring(duration: 0.18), value: pressed)
        .accessibilityLabel("Squeeze the pump")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSqueeze() }
    }
}

private struct BucketView: View {
    var fill: Double
    var dirty: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            BucketShape().fill(Theme.cream)
            BucketShape().fill(Color(hex: dirty ? 0x9C8B5A : 0x8EDBEA))
                .mask(alignment: .bottom) { Rectangle().frame(height: 90 * CGFloat(min(1, max(0, fill)))) }
            BucketShape().stroke(Theme.ink, lineWidth: 3)
            Text("🪣 Bucket").font(Theme.font(13, .bold)).offset(y: -96)
        }
        .frame(width: 110, height: 90)
        .padding(.top, 24)
        .animation(.easeOut(duration: 0.3), value: fill)
    }
}

private nonisolated struct BucketShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - 14, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + 14, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

private struct Thermometer: View {
    var value: Double

    var body: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                Capsule().fill(.white).frame(width: 20, height: 110).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                // The green "same as the tank" band
                Rectangle().fill(Theme.leaf.opacity(0.35)).frame(width: 20, height: 110 * 0.17).offset(y: -110 * 0.45)
                Capsule().fill(Theme.coral).frame(width: 10, height: max(10, 106 * CGFloat(value))).padding(.bottom, 2)
            }
            Text("\(Int(18 + value * 16))°C").font(Theme.font(20))
        }
    }
}

// MARK: - The fish in the care tank

/// Your fish swim around while you clean: curious ones come to look at
/// the sponge, everyone keeps away from the siphon.
@Observable
final class CareFish {
    struct Spot { var x: CGFloat; var y: CGFloat; var left: Bool; var tx: CGFloat; var ty: CGFloat; var next: Double }
    struct Line { var index: Int; var text: String; var until: Date }

    var spots: [Spot] = []
    var line: Line?
    @ObservationIgnored var lastPointer: CGPoint?
    @ObservationIgnored private var clock: Double = 0

    func reset(count: Int) {
        spots = (0..<count).map { i in
            Spot(x: 0.25 + CGFloat(i) * 0.25, y: 0.4 + CGFloat(i % 2) * 0.15, left: i % 2 == 1, tx: 0.5, ty: 0.45, next: 0)
        }
    }

    func say(_ text: String, count: Int) {
        guard count > 0 else { return }
        if spots.isEmpty { reset(count: count) }
        line = Line(index: Int.random(in: 0..<max(1, spots.count)), text: text, until: .now.addingTimeInterval(3.5))
    }

    func step(dt: Double, count: Int, attract: CGPoint?, flee: CGPoint?, now: Date) {
        if spots.count != count { reset(count: count) }
        clock += dt
        for i in spots.indices {
            var s = spots[i]
            if clock > s.next {
                s.tx = CGFloat.random(in: 0.12...0.88)
                s.ty = CGFloat.random(in: 0.25...0.7)
                s.next = clock + Double.random(in: 2.5...5)
            }
            var tx = s.tx, ty = s.ty
            if let a = attract, i == 0 {
                // The first fish is curious: it comes to watch your hand.
                tx = a.x + (a.x > 0.5 ? -0.12 : 0.12)
                ty = min(0.72, max(0.22, a.y))
            }
            if let f = flee, abs(s.x - f.x) < 0.2 {
                tx = f.x > 0.5 ? 0.15 : 0.85
                ty = 0.3
            }
            let dx = tx - s.x, dy = ty - s.y
            let k = CGFloat(min(1, dt * 1.2))
            s.x += dx * k
            s.y += dy * k + CGFloat(sin(clock * 2 + Double(i))) * 0.0008
            if abs(dx) > 0.01 { s.left = dx < 0 }
            spots[i] = s
        }
    }
}

/// A real fish net: a wire hoop with mesh, on a long handle. Food it has
/// caught shows in the mesh; over the bin it tips forward.
private struct FishNet: View {
    var load: Int
    var time: Double
    var tipping: Bool

    var body: some View {
        GeometryReader { geo in
            let hoop = CGPoint(x: geo.size.width * 0.3, y: geo.size.height * 0.62)
            let r: CGFloat = 38
            ZStack(alignment: .topLeading) {
                // Handle, up and to the right.
                Path { p in
                    p.move(to: CGPoint(x: hoop.x + r * 0.7, y: hoop.y - r * 0.7))
                    p.addLine(to: CGPoint(x: geo.size.width - 6, y: 8))
                }
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                Path { p in
                    p.move(to: CGPoint(x: hoop.x + r * 0.7, y: hoop.y - r * 0.7))
                    p.addLine(to: CGPoint(x: geo.size.width - 6, y: 8))
                }
                .stroke(Color(hex: 0xC98A5B), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                // The mesh bag.
                Path { p in
                    p.addEllipse(in: CGRect(x: hoop.x - r, y: hoop.y - r * 0.45, width: r * 2, height: r * 0.9))
                    p.move(to: CGPoint(x: hoop.x - r, y: hoop.y))
                    p.addQuadCurve(to: CGPoint(x: hoop.x + r, y: hoop.y),
                                   control: CGPoint(x: hoop.x + CGFloat(sin(time * 3)) * 6, y: hoop.y + r * 1.7))
                }
                .fill(.white.opacity(0.45))
                ForEach(0..<5, id: \.self) { k in
                    let x = hoop.x - r + CGFloat(k + 1) * r / 3
                    Path { p in
                        p.move(to: CGPoint(x: x, y: hoop.y))
                        p.addLine(to: CGPoint(x: hoop.x + (x - hoop.x) * 0.3, y: hoop.y + r * 1.1))
                    }
                    .stroke(Theme.ink.opacity(0.35), lineWidth: 1.5)
                }
                // What it has caught.
                ForEach(0..<min(load, 6), id: \.self) { k in
                    Circle().fill(Theme.coral).overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                        .position(x: hoop.x - 14 + CGFloat(k % 3) * 14, y: hoop.y + 14 + CGFloat(k / 3) * 10)
                }
                // The hoop rim.
                Ellipse().stroke(Theme.ink, lineWidth: 5)
                    .frame(width: r * 2, height: r * 0.9)
                    .position(hoop)
            }
            .rotationEffect(.degrees(tipping ? -55 : 0), anchor: UnitPoint(x: 0.3, y: 0.62))
            .animation(.spring(duration: 0.35), value: tipping)
        }
    }
}

/// The bin the net is emptied into (it fills up a little each time).
private struct BinView: View {
    var load: Int

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                Path { p in
                    p.move(to: CGPoint(x: w * 0.1, y: h * 0.18))
                    p.addLine(to: CGPoint(x: w * 0.9, y: h * 0.18))
                    p.addLine(to: CGPoint(x: w * 0.8, y: h))
                    p.addLine(to: CGPoint(x: w * 0.2, y: h))
                    p.closeSubpath()
                }
                .fill(Theme.leaf)
                ForEach(0..<min(load, 8), id: \.self) { k in
                    Circle().fill(Theme.coral).overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                        .position(x: w * (0.32 + CGFloat(k % 4) * 0.12), y: h * (0.88 - CGFloat(k / 4) * 0.1))
                }
                Path { p in
                    p.move(to: CGPoint(x: w * 0.1, y: h * 0.18))
                    p.addLine(to: CGPoint(x: w * 0.9, y: h * 0.18))
                    p.addLine(to: CGPoint(x: w * 0.8, y: h))
                    p.addLine(to: CGPoint(x: w * 0.2, y: h))
                    p.closeSubpath()
                    for k in 1...3 {
                        let x = w * (0.2 + CGFloat(k) * 0.15)
                        p.move(to: CGPoint(x: x, y: h * 0.3))
                        p.addLine(to: CGPoint(x: x - w * 0.02, y: h * 0.9))
                    }
                }
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                RoundedRectangle(cornerRadius: 6).fill(Theme.leafDark)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink, lineWidth: 4))
                    .frame(width: w * 0.95, height: h * 0.12)
                    .position(x: w / 2, y: h * 0.12)
            }
        }
        .accessibilityLabel("Bin")
    }
}

// MARK: - The tray and the tools

/// What waits in the tray: the sponge in its bucket of soapy water, or the
/// wiper, or the algae scraper. It bobs a little: "pick me up!"
private struct CareTray: View {
    let tool: AquaCareView.CareTool
    var resting: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            let bob = resting ? 0 : sin(timeline.date.timeIntervalSinceReferenceDate * 3) * 4
            ZStack(alignment: .bottom) {
                // The tray (a little shelf on the glass).
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(hex: 0xF3E3C3))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                    .frame(height: 26)
                if tool == .sponge {
                    // A bucket of soapy water with the sponge sitting in the foam.
                    ZStack(alignment: .top) {
                        BucketShape().fill(Color(hex: 0x7FC8F8))
                            .overlay(BucketShape().stroke(Theme.ink, lineWidth: 3))
                            .frame(width: 84, height: 60)
                            .offset(y: 18)
                        ForEach(0..<5, id: \.self) { k in
                            Circle().fill(.white)
                                .overlay(Circle().stroke(Color(hex: 0xBFE6FF), lineWidth: 1))
                                .frame(width: 18 + CGFloat(k % 2) * 6)
                                .offset(x: CGFloat(k - 2) * 16, y: 12)
                        }
                        CareToolView(tool: .sponge, soapy: true)
                            .scaleEffect(0.8)
                            .offset(y: -18 + bob)
                    }
                    .padding(.bottom, 10)
                } else {
                    CareToolView(tool: tool, soapy: false)
                        .rotationEffect(.degrees(-70))
                        .offset(y: -18 + bob)
                }
            }
        }
        .accessibilityLabel("Tray")
    }
}

/// A sponge, a squeegee wiper or an algae scraper.
private struct CareToolView: View {
    let tool: AquaCareView.CareTool
    var soapy: Bool

    var body: some View {
        switch tool {
        case .sponge:
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: 0xFFD54F))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                    .frame(width: 74, height: 48)
                // The green scrubby side.
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(hex: 0x5CC46B))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.ink, lineWidth: 2))
                    .frame(width: 74, height: 12)
                    .offset(y: -18)
                ForEach(0..<4, id: \.self) { k in
                    Circle().fill(Color(hex: 0xE0A92E)).frame(width: 6, height: 6)
                        .offset(x: CGFloat(k - 2) * 15 + 8, y: CGFloat(k % 2) * 10 + 2)
                }
                if soapy {
                    ForEach(0..<4, id: \.self) { k in
                        Circle().fill(.white.opacity(0.95))
                            .overlay(Circle().stroke(Color(hex: 0xBFE6FF), lineWidth: 1))
                            .frame(width: 14 + CGFloat(k) * 2)
                            .offset(x: CGFloat(k - 2) * 18 + 6, y: -26)
                    }
                }
            }
            .shadow(color: .black.opacity(0.25), radius: 4, y: 4)
        case .wiper:
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 4).fill(Theme.ink).frame(width: 110, height: 12)
                RoundedRectangle(cornerRadius: 6).fill(Theme.coral)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink, lineWidth: 2))
                    .frame(width: 22, height: 70)
            }
            .rotationEffect(.degrees(-10))
            .shadow(color: .black.opacity(0.25), radius: 4, y: 4)
        case .scraper:
            // A long-handled algae scraper: a flat blade at the end.
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(hex: 0xD8E1E8))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.ink, lineWidth: 2.5))
                    .frame(width: 70, height: 16)
                RoundedRectangle(cornerRadius: 4).fill(Theme.leaf)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.ink, lineWidth: 2))
                    .frame(width: 18, height: 18)
                Capsule().fill(Color(hex: 0x3B82F6))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                    .frame(width: 16, height: 80)
            }
            .rotationEffect(.degrees(-15))
            .shadow(color: .black.opacity(0.25), radius: 4, y: 4)
        }
    }
}

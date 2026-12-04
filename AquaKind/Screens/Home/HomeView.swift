import SwiftUI

/// The aquarium home screen: a real little pet tank. Care on the left,
/// "my stuff" on the right, the fish living their lives in the middle.
/// - Tap the glass: a soft "tik" and Bubbles swims to your finger.
/// - Tap a fish: it notices you (or gets grumpy if it's had enough).
/// - Double-tap a fish: it does a trick; give a treat and it gets better.
/// - Pinch to zoom in, drag to look around.
/// - Food: the tank zooms out and a food jar appears; shake it over the water.
/// - Mic: call a fish by its name, or blow bubbles.
/// Prototype: 2-Daily-10a-main.html, 2-Daily-10b-main-played.html
struct HomeView: View {
    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var tapBubbles: [TapBubble] = []
    @State private var ripples: [Ripple] = []
    @State private var tapsInARow = 0
    @State private var lastTap = Date.distantPast
    @State private var knocks: [Date] = []
    @State private var giggleUntil = Date.distantPast
    @State private var toast: (text: String, until: Date)?
    @State private var uiHidden = false
    /// Something made before, being changed in Aqua Art.
    @State private var editing: ArtEdit?
    /// "Photo with my fish" (the photo booth), from the Play corner.
    @State private var showBooth = false
    @State private var showAR = false
    /// The Eye's table view: the whole aquarium on a table, its fish as 2D pictures.
    @State private var tableView = false
    /// Which bottom-corner fan is open (Play or Explore), if any.
    @State private var openCorner: CornerFan.Corner?
    /// The buttons went away by themselves (nobody touched for a while):
    /// nothing on screen but the aquarium. Any touch brings them back.
    @State private var autoHidden = false
    @State private var lastTouch = Date.now
    static let idleHide: TimeInterval = 30
    /// The screen opened from the tank (Aqua Care, Missions…).
    @State private var screen: HomeScreen?
    @State private var showAquaArt = false
    /// "What shall we make?" over the tank, and what was picked there.
    @State private var showCreateMenu = false
    @State private var createCategory = ArtCategory.fish
    /// 🎉 Themes, and whether a newly built theme aquarium goes straight to drawing.
    @State private var showThemes = false
    /// Themes is still locked: its card shows the goal (build My Tank first).
    @State private var showThemesLocked = false
    /// The "Bubbles is hungry" guide has begun (she then stays until Food is tapped).
    @State private var hungryIntroStarted = false
    /// A plant or decoration just made: hold it to drag it anywhere, ✓ when done.
    @State private var placingArt: TankArt.ID?
    /// Discover & Build (docs/Theme_Discover.md): the board, the thing being
    /// made, and the "3 of 10 made" line for when it's placed.
    @State private var showDiscover = false
    @State private var pendingDiscovery: Discovery?
    @State private var placedNote: String?
    @State private var placedReward = ""
    @State private var screenWidth: CGFloat = 1194
    @State private var drawAfterThemes = false
    /// A brand-new theme aquarium filling up (then "What shall we make?").
    @State private var arrivingTheme: ThemeDay?
    /// The theme aquarium's moment (⭐ Lights for Christmas) was tapped.
    @State private var themeMomentAt: Date?
    /// ⭐ A theme stamp just earned ("christmas-2026"), thumping onto the tank once.
    @State private var stampMoment: String?
    @State private var appeared = Date.now

    // The 3D tank
    /// The last "come here!" (a tap, a call by name, a new plant…).
    @State private var call: FishCall?
    /// Things happening in the tank (food, tricks, taps…), newest last.
    @State private var events: [TankEvent] = []
    /// Where every fish is on screen right now (the 2D fish keep it updated).
    @State private var tracker = TankTracker()
    /// When a fish came back from Aqua Art: happy spin and hearts.
    @State private var celebrateStart = Date.distantPast
    /// Which fish is celebrating (nil = Bubbles).
    @State private var celebrating: Fish.ID?
    /// A plant that was just planted: the seed falls in and it sprouts.
    @State private var growingPlant: (kind: PlantKind, start: Date)?

    // Zoom and look around
    @State private var zoom: CGFloat = 1
    @GestureState private var zoomStart: CGFloat?
    @State private var pan: CGSize = .zero
    @GestureState private var panStart: CGSize?
    /// Sideways scroll of the wide tank (0 = centred).
    @State private var scrollX: CGFloat = 0
    /// The finger moved during this touch (so it's a swipe, not a hold).
    @State private var holdMoved = false
    /// A plant, decoration or drawing being carried to a new spot (hold it, then drag;
    /// pinch to make it bigger or smaller).
    @State private var carrying: (item: TankItemID, start: CGPoint)?
    @State private var carryOffset: CGSize = .zero
    @State private var carryScale: CGFloat = 1
    @State private var pickTask: Task<Void, Never>?
    /// The tank's size when the item was picked up (for turning a drag into design units).
    @State private var carrySize: CGSize = .zero
    /// How much wider than the screen the tank is.
    /// The tank is this many screens wide (swipe to look along it).
    static let tankWidth: CGFloat = 3.4
    /// Dev panel: the wide, swipeable tank (off while we check the fish
    /// that sometimes don't show in the wide 3D view).
    @AppStorage("home.wideTank") private var wideTankOn = true
    /// The length the child picked when building the tank (up to 3.4 screens).
    private var tankWidth: CGFloat { wideTankOn ? game.data.tankLook.homeTankWidth : 1 }

    // Tricks and treats
    @State private var lastFishTap: (id: Fish.ID, at: Date, count: Int)?
    /// Waits a moment after a double tap, in case a third tap is coming.
    @State private var trickTask: Task<Void, Never>?
    /// A fish leaping right out of the aquarium (zoomed all the way out).
    @State private var leap: HomeLeap?
    @State private var treatOffer: TreatOffer?

    // Feeding
    @State private var feeding = false
    /// Everyone ate: when feeding ends, the guide suggests what to do next
    /// (children were left wondering what to do after a meal).
    @State private var makeIdeaPending = false
    @State private var showMakeIdea = false
    @AppStorage(GuideSettings.character) private var guideCharacterRaw = GuideKind.turtle.rawValue
    /// Free play between the guided bits (after colouring Bubbles, after the
    /// first meal): no guide, just the child and the fish.
    @State private var playBreakUntil = Date.distantPast
    static let playBreak: TimeInterval = 12
    @State private var jarX: CGFloat = 0
    @State private var jarShakeAt = Date.distantPast
    @State private var lastShake = Date.distantPast
    @State private var dragLastX: CGFloat?
    @State private var dragDirection: CGFloat = 0
    @State private var dragTravel: CGFloat = 0
    @State private var reversals: [Date] = []
    @State private var feedNote: (text: String, color: Color)?

    // Voice
    @State private var voice = FishVoice()
    /// The "talk with your fish" panel is open.
    @State private var blower = BubbleBlower()
    @State private var lastBlowBubble = Date.distantPast
    @State private var lastBlowCall = Date.distantPast

    @State private var flashAt = Date.distantPast

    // Holding a finger on the glass.
    @State private var holdStart: (point: CGPoint, at: Date)?
    @State private var holdTask: Task<Void, Never>?

    private var fishName: String { game.bubbles?.name ?? "Bubbles" }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: reduceMotion && !feeding)) { timeline in
                let now = timeline.date
                let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
                // The tank is wider than the screen: swipe to look left and right,
                // and the fish swim off the edges. (Feeding brings everyone back
                // into view: the tank is screen-wide then.)
                // (Feeding keeps the real long tank too: it shows the part you're
                // looking at, and the fish swim over to the food.)
                let wide = CGSize(width: tableView ? geo.size.width : geo.size.width * tankWidth,
                                  height: geo.size.height)
                ZStack {
                    if tableView {
                        TankOnTable(fishes: game.fishInTank, look: game.data.tankLook,
                                    plants: game.data.plants.filter(\.isInTank), decor: game.data.decor,
                                    art: game.data.art) {
                            withAnimation(.spring(duration: 0.5)) { tableView = false }
                        }
                        .featureIntro(.tableView)
                    } else {
                        // Feeding: you see the whole aquarium standing in the room.
                        if feeding || zoom < 0.99 { RoomBackdrop().ignoresSafeArea() }
                        tankScene(size: wide, t: t, now: now)
                            .offset(x: !wideTankOn ? 0 : scrollX)
                            .frame(width: geo.size.width, height: geo.size.height)
                            // Feeding: only the part on screen, inside the aquarium frame.
                            .clipShape(Rectangle().inset(by: feeding ? 0 : -100_000))
                            .scaleEffect(feeding ? 0.8 : zoom, anchor: feeding ? .bottom : .center)
                            .offset(feeding ? .zero : pan)
                            .simultaneousGesture(zoomGesture(size: geo.size))
                            .simultaneousGesture(panGesture(size: geo.size))
                        if feeding {
                            FeedingAquariumFrame(size: geo.size).allowsHitTesting(false)
                        } else if zoom < 0.99 {
                            // Zoomed out: the whole aquarium stands in the room, lid and stand and all.
                            wholeAquariumFrame(screen: geo.size).allowsHitTesting(false)
                        }
                    }

                    if isNight(now) {
                        nightSky
                    }

                    if feeding {
                        feedingChrome(size: geo.size, now: now)
                            .featureIntro(.feeding)
                            .transition(.opacity)
                    } else if !uiHidden {
                        chrome(size: geo.size, now: now)
                            .transition(.opacity)
                        popups(now: now)
                    } else if !tableView && !autoHidden {
                        watchModeButtons(size: geo.size)
                    }

                    // The camera flash.
                    let flash = now.timeIntervalSince(flashAt)
                    if flash < 0.4 {
                        Color.white.opacity(0.8 * (1 - flash / 0.4)).ignoresSafeArea().allowsHitTesting(false)
                    }
                }
                .clipped()
                // First visit: lights down, spotlight on white Bubbles, the guide points at Aqua Art.
                // Then: Bubbles is hungry → tap Aqua Care, then Food. After that first meal: a tour.
                .overlayPreferenceValue(GuideTargetKey.self) { anchors in
                    if showHomeIntro {
                        GeometryReader { proxy in
                            HomeIntroSpotlight(target: anchors["aquaArt"].map { proxy[$0] },
                                               fish: { bubblesOnScreen(tank: wide, screen: geo.size) }) {
                                game.finishHomeIntro()
                                showAquaArt = true
                            }
                        }
                    } else if showHungryIntro(now: now) {
                        GeometryReader { proxy in
                            HomeIntroSpotlight(target: anchors["care"].map { proxy[$0] },
                                               fish: { bubblesOnScreen(tank: wide, screen: geo.size) },
                                               lines: HomeIntroSpotlight.hungryLines,
                                               fishSays: "I'm sooo hungry! Is it food time?",
                                               targetName: "Aqua Care", calmLines: 2) {
                                game.finishFeedIntro()
                                // Food lives in Aqua Care now: its to-do row has the Food button.
                                screen = .care
                            }
                            .onAppear { hungryIntroStarted = true }
                        }
                    } else if showTour {
                        GeometryReader { proxy in
                            HomeTour(targets: anchors.mapValues { proxy[$0] }) {
                                withAnimation(.easeOut(duration: 0.3)) { game.finishTour() }
                                // The tour ends on today's Missions: what to do next.
                                screen = .missions
                            }
                        }
                    }
                }
            }
            .overlay(alignment: .top) {
                TimelineView(.periodic(from: .now, by: 1)) { timeline in guideBreakChrome(now: timeline.date) }
            }
            .overlay {
                if let leap {
                    TimelineView(.animation) { timeline in leap.view(at: timeline.date) }
                        .allowsHitTesting(false)
                }
            }
            .onChange(of: showAquaArt) { _, open in
                // Back from colouring Bubbles: play with him first, then he gets hungry.
                if !open, game.data.homeIntroDone, !game.data.feedIntroDone, !(game.bubbles?.isBlank ?? true) {
                    playBreakUntil = .now.addingTimeInterval(Self.playBreak)
                }
            }
            .onChange(of: feeding) { _, on in
                // After the first meal: a little play time before the tour.
                if !on, game.data.feedIntroDone, !game.data.tourDone {
                    playBreakUntil = .now.addingTimeInterval(Self.playBreak)
                }
            }
            // Any touch counts as "someone's here" (and brings the buttons back).
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        lastTouch = .now
                        if autoHidden {
                            withAnimation(.easeInOut(duration: 0.3)) { autoHidden = false; uiHidden = false }
                        }
                    }
            )
            .task {
                // Nobody touched for a while: everything fades away, just the aquarium.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    // Somewhere else (another screen, Aqua Art, a card…): that time
                    // doesn't count as "nobody touched". Coming back to Home starts
                    // the 30 seconds again, so the buttons don't vanish on return.
                    let away = feeding || screen != nil || showAquaArt || showAR || tableView || showBooth
                        || showCreateMenu || showThemes || showThemesLocked || showDiscover || showMakeIdea
                        || placingArt != nil || !game.celebrations.isEmpty
                    if away {
                        lastTouch = .now
                        // Faded by themselves before? Back when the child comes back.
                        if autoHidden { autoHidden = false; uiHidden = false }
                        continue
                    }
                    let calm = game.data.tourDone && !uiHidden
                    if calm, Date.now.timeIntervalSince(lastTouch) > Self.idleHide {
                        withAnimation(.easeInOut(duration: 0.8)) { autoHidden = true; uiHidden = true }
                    }
                }
            }
            .background(Theme.waterDeep)
            .background(ShakeDetector { deviceShaken() })
            .onChange(of: geo.size.width, initial: true) { _, w in screenWidth = w }
            .onChange(of: blower.strength) { _, strength in blowing(strength, size: geo.size) }
        }
        .ignoresSafeArea()
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: tapBubbles.count)
        .sensoryFeedback(.success, trigger: giggleUntil)
        .fullScreenCover(item: $screen) { destination($0) }
        .fullScreenCover(isPresented: $showBooth) { PhotoBooth() }
        .fullScreenCover(isPresented: $showAR) { ARTankView().featureIntro(.room) }
        .onAppear(perform: appear)
        // "Come here!": the called fish (or everyone) swim over, in 2D.
        .onChange(of: call) { _, newCall in
            if let newCall { answer(newCall) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                game.startDay()
                SoundPlayer.shared.playMusic(bedtime: game.data.bedtime)
            }
        }
        // 🎉 Themes. A brand-new theme aquarium fills up with water, then
        // "What shall we make?" rises by itself (docs/Theme_Christmas.md §6–7).
        .fullScreenCover(isPresented: $showThemes, onDismiss: {
            guard drawAfterThemes else { return }
            drawAfterThemes = false
            editing = nil
            createCategory = .fish
            if let theme = game.activeTheme {
                arrivingTheme = theme
            } else {
                showAquaArt = true
            }
        }) {
            ThemesView { draw in drawAfterThemes = draw }
        }
        // First look: call Bubbles up into the middle, under the light.
        .task(id: showHomeIntro || (game.data.homeIntroDone && !game.data.feedIntroDone)) {
            guard showHomeIntro || (game.data.homeIntroDone && !game.data.feedIntroDone), let id = game.bubbles?.id else { return }
            try? await Task.sleep(for: .seconds(1.0))
            call = FishCall(fishID: id, point: SwimPath.home, start: .now, duration: 1.6)
        }
        // A brand-new theme aquarium filling up (about 3 s, no buttons).
        .overlay {
            if let theme = arrivingTheme {
                ThemeArrivalView(theme: theme) {
                    arrivingTheme = nil
                    // A theme with things to discover opens its board; others the usual card.
                    if theme.discovery != nil { showDiscover = true } else { showCreateMenu = true }
                }
                .transition(.opacity)
            }
        }
        // ⭐ A theme stamp, the moment it's earned (story played + one thing made).
        .overlay {
            if let id = stampMoment, let theme = game.activeTheme, let year = game.currentTank.year,
               game.tankID(theme, year: year) == id {
                ThemeStampMoment(theme: theme, year: year) { stampMoment = nil }
            }
        }
        .onChange(of: game.activeStamp) { _, earned in
            guard let earned, !StampShown.seen(earned) else { return }
            Task {
                // Wait until the child is back looking at the tank, and the new thing has arrived.
                while showAquaArt || showThemes || screen != nil || showDiscover {
                    try? await Task.sleep(for: .seconds(0.3))
                }
                try? await Task.sleep(for: .seconds(1.8))
                guard game.activeStamp == earned, !StampShown.seen(earned) else { return }
                StampShown.mark(earned)
                stampMoment = earned
            }
        }
        // Themes still locked: what it is, and the goal to open it.
        .overlay {
            if showThemesLocked {
                ThemesLockedCard(onMake: {
                    showThemesLocked = false
                    openCreate()
                }, onClose: { showThemesLocked = false })
            }
        }
        // The goal is reached: Themes opens, with a little celebration.
        .onChange(of: game.meetsThemeGoal, initial: true) { _, met in
            guard met, game.openThemes() else { return }
            SoundPlayer.shared.play(.yay, volume: 0.7)
            toast = ("🎉 Themes are open! Tap Themes to see festivals and special days.", .now.addingTimeInterval(5))
        }
        // Discover & Build: the theme's real things to make.
        .overlay {
            if showDiscover, let theme = game.activeTheme, let discovery = theme.discovery {
                DiscoverBoard(theme: theme, discovery: discovery, onMake: { thing in
                    pendingDiscovery = thing
                    createCategory = thing.kind
                    editing = nil
                    showDiscover = false
                    showAquaArt = true
                }, onAnything: {
                    showDiscover = false
                    showCreateMenu = true
                }, onClose: { showDiscover = false })
            }
        }
        // "What shall we make?": a small card over the live tank.
        .overlay {
            if showCreateMenu {
                CreateMenu(onPick: { category in
                    createCategory = category
                    showCreateMenu = false
                    showAquaArt = true
                }, onClose: { showCreateMenu = false })
            }
        }
        .fullScreenCover(isPresented: $showAquaArt, onDismiss: { editing = nil; pendingDiscovery = nil }) {
            // Bubbles still white: straight to him (that's the story).
            // Otherwise straight to the paper, for what was picked on the card.
            let first: Fish.ID? = editing == nil ? game.bubbles.flatMap { $0.isBlank ? $0.id : nil } : nil
            AquaArtView(fishID: first, create: createCategory, edit: editing, discovery: editing == nil ? pendingDiscovery : nil,
                        onPlanted: plantedNewPlant, onMade: madeTankArt, onFinish: { id, earned in
                // The camera has just dived into the water: switch to the home
                // tank with no slide, then that fish swims to the middle and spins.
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) { showAquaArt = false }
                celebrating = id
                call = FishCall(fishID: id, point: SwimPath.home, start: .now, duration: 1.0, spin: true)
                celebrateStart = .now.addingTimeInterval(1.0)
                giggleUntil = .now.addingTimeInterval(4.5)
                if let note = takeDiscovery() {
                    toast = (note, .now.addingTimeInterval(4.5))
                } else if earned > 0 {
                    let name = game.data.fish.first { $0.id == id }?.name ?? fishName
                    toast = ("\(name) has colours! +\(earned) stars", .now.addingTimeInterval(4))
                }
            })
        }
    }

    private func appear() {
        appeared = .now
        game.startDay()
        Task { await FishReminders.refresh(game) }
        SoundPlayer.shared.playMusic(bedtime: game.data.bedtime)
        // The fish come to the glass to say hello.
        if !(game.bubbles?.isBlank ?? true) && !isNight(.now) {
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                send(.greet)
            }
        }
    }

    // MARK: - The tank (zooms and pans as one)

    private func tankScene(size: CGSize, t: Double, now: Date) -> some View {
        ZStack {
            TankBackdrop(style: .plain, time: t, sand: game.data.tankLook.sand.color,
                         sandShape: game.data.tankLook.sandShape, aquariumWalls: true,
                         floorDepth: game.data.tankLook.depthScale)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { location in
                    tap(at: location, size: size, now: .now)
                }
                .accessibilityElement()
                .accessibilityLabel("Aquarium water")
                .accessibilityHint("Tap and \(fishName) swims to you. Double-tap a fish for a trick.")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { tapWater(at: size.fromDesign(450, 300), size: size, now: .now) }
            // A theme aquarium: the theme's own tint and little pictures drifting up.
            if let theme = game.activeTheme {
                ThemeWaterLayer(theme: theme)
                // Fairy lights on the glass, and the theme's moment (themes with creative guidance).
                if theme.creative != nil {
                    ThemeMomentLayer(theme: theme, start: themeMomentAt)
                }
            }
            // The rock picked when building the tank, drawn the same as there.
            DecorLayer(decor: game.data.decor.filter { $0.kind != game.data.tankLook.starterRock?.decor && $0.inTank }, size: size,
                       moving: carrying?.item, moveOffset: carryOffset, moveScale: carryScale)
            if let rock = game.data.tankLook.starterRock { StarterRockLayer(rock: rock, size: size, sandShape: game.data.tankLook.sandShape) }
            PlantsLayer(plants: game.data.plants.filter(\.isInTank), size: size, time: t,
                        growing: growingPlant?.kind, growStart: growingPlant?.start ?? .distantPast, now: now,
                        moving: carrying?.item, moveOffset: carryOffset, moveScale: carryScale)
            // Decor outlines and plants or decorations drawn in Aqua Art.
            TankArtLayer(art: game.data.art, size: size, time: t,
                         moving: carrying?.item, moveOffset: carryOffset, moveScale: carryScale)
            // Just made: a glowing ring round it until the child taps ✓.
            if let id = placingArt, carrying == nil, let item = game.data.art.first(where: { $0.id == id }) {
                let placed = TankArtLayer.placement(of: item)
                let foot = size.fromDesign(placed.x, placed.y)
                let h = item.height * size.designScale * placed.scale
                let w = h * CGFloat(item.outline == nil ? item.aspect : 0.85)
                let pulse = 0.5 + 0.5 * sin(t * 4)
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Theme.sunshine, style: StrokeStyle(lineWidth: 5, dash: [14, 8]))
                    .frame(width: w + 36, height: h + 36)
                    .position(x: foot.x, y: foot.y - h / 2)
                    .opacity(0.55 + 0.45 * pulse)
                    .allowsHitTesting(false)
            }

            fishLayer(size: size, now: now)
                .allowsHitTesting(false)

            // What Aqua Care fixes, on the real tank: smudges, dirt, cloudy water, algae.
            if !(game.bubbles?.isBlank ?? true) {
                let day = game.today(now: now)
                TankConditionLayer(smudges: game.isDone(.wipeGlass, now: now) ? 0 : day.smudges,
                                   dirt: game.isDone(.cleanSand, now: now) ? 0 : day.waste,
                                   cloudy: 1 - game.cleanLevel(now: now),
                                   algae: game.algaeDue)
            }

            // The front glass you tap on: a soft shine over everything.
            GlassFront()
            RipplesLayer(ripples: ripples, now: now)
                .allowsHitTesting(false)
            heartsLayer(size: size, now: now)
                .allowsHitTesting(false)
            TapBubblesLayer(bubbles: tapBubbles, now: now)
                .allowsHitTesting(false)

            // (While the guide is talking, the fish's own bubbles wait: one voice at a time.)
            if (!uiHidden || feeding) && !showHomeIntro && !showHungryIntro(now: now) && !showTour {
                speechLayer(size: size, now: now)
                    .allowsHitTesting(false)
                trickHint(now: now)
                    .allowsHitTesting(false)
                treatButton(now: now)
            }
        }
        .frame(width: size.width, height: size.height)
        .simultaneousGesture(holdGesture(size: size))
    }

    /// Every fish, swimming in 2D: drawn fish as their drawing, Bubbles (and
    /// any fish coloured from the outline) as the 2D Bubbles picture.
    /// Only drawn while you can actually see the tank.
    @ViewBuilder
    private func fishLayer(size: CGSize, now: Date) -> some View {
        if !showAquaArt, !showAR, screen == nil {
            TankFoodLayer(events: events, leftovers: game.today(now: now).leftovers, night: isNight(now),
                          fishes: game.fishInTank, size: size, tracker: tracker)
                .position(x: size.width / 2, y: size.height / 2)
            DrawnFishLayer(fishes: game.fishInTank.map(PaintedFishArt.drawable), size: size,
                           sharpness: feeding ? 1 : zoom, tracker: tracker)
                .position(x: size.width / 2, y: size.height / 2)
        }
    }

    /// A call, for the 2D fish: each one called swims to the spot.
    private func answer(_ call: FishCall) {
        let spot = CGPoint(x: call.point.x / Theme.designSize.width, y: call.point.y / Theme.designSize.height)
        let ids = call.everyone ? game.fishInTank.map(\.id) : [call.fishID ?? game.bubbles?.id].compactMap { $0 }
        for id in ids { tracker.drawnCalls[id] = (spot, call.start) }
    }

    private func send(_ kind: TankEvent.Kind) {
        events.append(TankEvent(kind: kind))
        if events.count > 40 { events.removeFirst(events.count - 40) }
        if events.count > 30 { events.removeFirst(events.count - 30) }
    }

    private func isNight(_ now: Date) -> Bool { game.isNight(now: now) }

    private var nightSky: some View {
        ZStack(alignment: .topTrailing) {
            Color(hex: 0x0B1A3A).opacity(0.45)
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 54))
                .foregroundStyle(Theme.lemon)
                .padding(.top, 120)
                .padding(.trailing, 180)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: Zoom and look around

    private func zoomGesture(size: CGSize) -> some Gesture {
        MagnifyGesture()
            .updating($zoomStart) { value, start, _ in
                guard !feeding else { return }
                // Carrying something: a pinch makes it bigger or smaller instead.
                if carrying != nil {
                    carryScale = min(2.5, max(0.4, value.magnification))
                    return
                }
                if start == nil { start = zoom }
                // Pinch out to see the whole (wide) aquarium standing in the room,
                // or in to look closer.
                zoom = min(2.2, max(minZoom, (start ?? 1) * value.magnification))
                if zoom < 1 { scrollX = 0 }
                pan = clampedPan(pan, size: size)
            }
    }

    private func panGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .updating($panStart) { value, start, _ in
                guard !feeding, carrying == nil else { return }
                if zoom < 0.98 { return }   // zoomed out: the whole tank is in view
                guard zoom > 1.02 else {
                    // Not zoomed in: a swipe looks along the wide tank.
                    if start == nil { start = CGSize(width: scrollX, height: 0) }
                    let maxX = size.width * (tankWidth - 1) / 2
                    scrollX = min(maxX, max(-maxX, (start?.width ?? 0) + value.translation.width))
                    return
                }
                if start == nil { start = pan }
                let from = start ?? .zero
                pan = clampedPan(CGSize(width: from.width + value.translation.width,
                                        height: from.height + value.translation.height), size: size)
            }
    }

    /// Far enough out to see the whole aquarium with room around it.
    private var minZoom: CGFloat { 0.78 / tankWidth }

    /// The aquarium round the zoomed-out tank: the lid with its light, the
    /// glass edges, and the wooden stand underneath.
    private func wholeAquariumFrame(screen: CGSize) -> some View {
        let w = screen.width * tankWidth * zoom
        let h = screen.height * zoom
        let centre = CGPoint(x: screen.width / 2 + pan.width, y: screen.height / 2 + pan.height)
        return ZStack {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Theme.ink, lineWidth: 6)
                .frame(width: w + 6, height: h + 6)
                .position(centre)
            AquariumLid(width: w + 24)
                .position(x: centre.x, y: centre.y - h / 2 - 12)
            AquariumStand(width: w + 40)
                .position(x: centre.x, y: centre.y + h / 2 + 26)
        }
        .frame(width: screen.width, height: screen.height)
    }

    private func clampedPan(_ p: CGSize, size: CGSize) -> CGSize {
        let maxX = max(0, (zoom - 1) * size.width / 2)
        let maxY = max(0, (zoom - 1) * size.height / 2)
        return CGSize(width: min(maxX, max(-maxX, p.width)), height: min(maxY, max(-maxY, p.height)))
    }

    private func resetZoom() {
        withAnimation(.spring(duration: 0.4)) {
            zoom = 1
            pan = .zero
        }
    }

    // MARK: Taps: the glass, a fish, a double-tap

    private func tap(at point: CGPoint, size: CGSize, now: Date) {
        guard !feeding else { return }
        // The fish the child drew notice it too (dart away, or come to look).
        tracker.lastTap = (point, now)
        if let id = tracker.fish(at: point) {
            tapFish(id, at: point, size: size, now: now)
        } else {
            tapWater(at: point, size: size, now: now)
        }
    }

    private func tapFish(_ id: Fish.ID, at point: CGPoint, size: CGSize, now: Date) {
        SoundPlayer.shared.play(.glass, volume: 0.4)
        ripples.removeAll { now.timeIntervalSince($0.born) > 1 }
        ripples.append(Ripple(center: point, born: now))
        if let last = lastFishTap, last.id == id, now.timeIntervalSince(last.at) < 0.45 {
            let count = last.count + 1
            lastFishTap = (id, now, count)
            let zoomedOut = zoom < 0.98
            if count >= 3 && zoomedOut {
                // Triple tap with the whole aquarium in view: it leaps right out!
                trickTask?.cancel()
                lastFishTap = nil
                leapOut(id, at: point, tank: size)
            } else if count == 2 {
                if zoomedOut {
                    // Wait a moment: a third tap means "jump out".
                    trickTask?.cancel()
                    trickTask = Task {
                        try? await Task.sleep(for: .seconds(0.4))
                        guard !Task.isCancelled else { return }
                        doTrick(id, now: .now)
                    }
                } else {
                    lastFishTap = nil
                    doTrick(id, now: now)
                }
            }
        } else {
            lastFishTap = (id, now, 1)
            send(.poke(id))
        }
        countPlayTap(now: now)
    }

    /// The fish jumps out over the rim, flies above the lid and splashes back in.
    private func leapOut(_ id: Fish.ID, at point: CGPoint, tank: CGSize) {
        guard leap == nil, let fish = game.data.fish.first(where: { $0.id == id }) else { return }
        // Tank point → screen point (the tank is centred, then scaled round the screen's middle).
        let screenW = tank.width / tankWidth, h = tank.height
        let x = point.x - (tank.width - screenW) / 2
        let from = CGPoint(x: screenW / 2 + (x - screenW / 2) * zoom, y: h / 2 + (point.y - h / 2) * zoom)
        let rimTop = h / 2 - h / 2 * zoom
        let goRight = from.x < screenW / 2
        let dx = (goRight ? 1 : -1) * screenW * zoom * 0.22
        leap = HomeLeap(fish: fish, start: .now, from: from, rimTop: rimTop, tankHeight: h * zoom, dx: dx, scale: zoom)
        // Where it splashes back in, in the tank's own space: the fish carries on from there.
        let landScreen = CGPoint(x: from.x + dx, y: rimTop + h * zoom * 0.35)
        let landTank = CGPoint(x: screenW / 2 + (landScreen.x - screenW / 2) / zoom + (tank.width - screenW) / 2,
                               y: h / 2 + (landScreen.y - h / 2) / zoom)
        let landDesign = CGPoint(x: landTank.x / tank.width * Theme.designSize.width,
                                 y: landTank.y / tank.height * Theme.designSize.height)
        send(.leap(id, landing: landDesign))
        tracker.drawnLeaps[id] = (Date.now.addingTimeInterval(HomeLeap.duration), CGPoint(x: landTank.x / tank.width, y: landTank.y / tank.height))
        SoundPlayer.shared.play(.whoosh, volume: 0.7)
        Task {
            try? await Task.sleep(for: .seconds(HomeLeap.duration * 0.95))
            SoundPlayer.shared.play(.bubble, volume: 0.8)
            leap = nil
        }
    }

    private func tapWater(at point: CGPoint, size: CGSize, now: Date) {
        // A soft "tik" on the glass, and a little ripple.
        SoundPlayer.shared.play(.glass, volume: 0.5)
        ripples.removeAll { now.timeIntervalSince($0.born) > 1 }
        ripples.append(Ripple(center: point, born: now))

        let finger = CGPoint(x: point.x / size.width * Theme.designSize.width,
                             y: point.y / size.height * Theme.designSize.height)

        // Lots of hard knocking scares fish (in real tanks too).
        knocks.removeAll { now.timeIntervalSince($0) > 2 }
        knocks.append(now)
        if knocks.count >= 7 {
            knocks = []
            send(.startle(finger))
            toast = ("Gentle taps! Knocking on the glass scares real fish.", now.addingTimeInterval(4))
            return
        }

        // Bubbles dashes over from wherever he's exploring so his mouth
        // meets your finger…
        guard let bubbles = game.bubbles, bubbles.isInTank, !isNight(now) else {
            countPlayTap(now: now)
            return
        }
        let current = tracker.designPoint(of: bubbles.id) ?? SwimPath.home
        let facingLeft = finger.x < current.x
        let target = SwimPath.target(forFinger: finger, facingLeft: facingLeft)
        let duration = SwimPath(from: current, to: target, start: now).duration
        call = FishCall(point: target, facingLeft: facingLeft, start: now, duration: duration)

        // …then blows you three little bubbles when he gets there.
        let arrive = now.addingTimeInterval(duration * 0.95)
        tapBubbles.removeAll { now.timeIntervalSince($0.born) > $0.life }
        let mouth = size.fromDesign(target.x + (facingLeft ? -1 : 1) * SwimPath.mouth.x, target.y + SwimPath.mouth.y)
        tapBubbles += [
            TapBubble(origin: mouth, born: arrive, radius: 7, drift: -5),
            TapBubble(origin: mouth, born: arrive.addingTimeInterval(0.18), radius: 5.5, drift: 6),
            TapBubble(origin: mouth, born: arrive.addingTimeInterval(0.36), radius: 4, drift: -3),
        ]
        countPlayTap(now: now)
    }

    private func countPlayTap(now: Date) {
        tapsInARow = now.timeIntervalSince(lastTap) < 3 ? tapsInARow + 1 : 1
        lastTap = now
        if tapsInARow == GameRules.giggleAfterTaps {
            giggleUntil = now.addingTimeInterval(2.5)
        }
        let earned = game.registerWaterTap(now: now)
        if earned > 0 {
            toast = ("Play mission done! +\(earned) stars", now.addingTimeInterval(3))
            SoundPlayer.shared.play(.sparkle)
        }
    }

    // MARK: Tricks and treats

    struct TreatOffer {
        let fishID: Fish.ID
        let trick: Trick
        let ready: Date
        let until: Date
    }

    /// A trick, chosen by the fish's mood: a hungry fish won't, a sleepy one
    /// is lazy about it, others pick one they know.
    private func doTrick(_ id: Fish.ID, trick wanted: Trick? = nil, now: Date) {
        guard let fish = game.data.fish.first(where: { $0.id == id }) else { return }
        let hungry = game.foodLevel(now: now) < 0.3
        if hungry || isNight(now) {
            tracker.say(id, FishTalk.trickRefused(hungry: hungry, sleeping: isNight(now)), interrupt: true)
            return
        }
        let trick: Trick
        if let wanted {
            guard fish.skill(wanted) != nil else {
                tracker.say(id, "I don't know how to \(wanted.title.lowercased()) yet!", interrupt: true)
                return
            }
            trick = wanted
        } else {
            trick = fish.knownTricks.randomElement() ?? .roll
        }
        var skill = fish.skill(trick) ?? 10
        // Sleepy fish do a lazy, half-hearted version.
        if fish.traits == .sleepy && Bool.random() { skill = max(5, skill / 2) }
        send(.trick(id, trick, skill: skill))
        // Every fish does it in 2D (DrawnFishLayer reads this).
        tracker.drawnTricks[id] = (trick, skill, .now)
        game.markTrickHintSeen()
        let duration = 0.9 + Double(100 - skill) / 100 * 0.9
        treatOffer = TreatOffer(fishID: id, trick: trick, ready: now.addingTimeInterval(duration),
                                until: now.addingTimeInterval(duration + 5))
    }

    private func giveTreat(_ offer: TreatOffer) {
        treatOffer = nil
        guard let fish = game.data.fish.first(where: { $0.id == offer.fishID }) else { return }
        switch game.giveTreat(to: offer.fishID, for: offer.trick) {
        case .learned(let skill, let unlocked):
            send(.treat(offer.fishID))
            game.raiseTrust([offer.fishID], by: 3)
            SoundPlayer.shared.play(.sparkle)
            if let unlocked {
                toast = ("\(fish.name) can learn a new trick: \(unlocked.title)!", .now.addingTimeInterval(4))
            } else {
                toast = ("\(fish.name)'s \(offer.trick.title.lowercased()): \(skill)%", .now.addingTimeInterval(3))
            }
        case .tooMany:
            toast = ("That's enough treats today. Too many treats make fish sick!", .now.addingTimeInterval(4))
        }
    }

    @ViewBuilder
    private func treatButton(now: Date) -> some View {
        if let offer = treatOffer, now >= offer.ready, now < offer.until,
           let p = tracker.positions[offer.fishID] {
            Button { giveTreat(offer) } label: {
                Label("Give a treat", systemImage: "gift.fill")
                    .font(Theme.font(17, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Capsule().fill(Theme.sunshine))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
            }
            .buttonStyle(.plain)
            .scaleEffect(1 + 0.05 * sin(now.timeIntervalSinceReferenceDate * 6))
            .position(x: p.x, y: p.y + (tracker.radius[offer.fishID] ?? 50) + 34)
            .transition(.scale.combined(with: .opacity))
        }
    }

    /// The first time: a pulsing ring on Bubbles says "double-tap me".
    @ViewBuilder
    private func trickHint(now: Date) -> some View {
        if !game.data.trickHintSeen, !(game.bubbles?.isBlank ?? true), !feeding,
           now.timeIntervalSince(appeared) > 8, let id = game.bubbles?.id, let p = tracker.positions[id] {
            let pulse = (now.timeIntervalSinceReferenceDate * 1.2).truncatingRemainder(dividingBy: 1)
            let r = (tracker.radius[id] ?? 50) * (1.2 + 0.4 * pulse)
            Circle()
                .strokeBorder(Theme.sunshine, lineWidth: 5)
                .frame(width: r * 2, height: r * 2)
                .opacity(1 - pulse)
                .position(p)
        }
    }

    // MARK: Calling fish by name

    private func callByName() {
        Task {
            await voice.listen(for: game.fishInTank) { id, trick in
                if let id {
                    callFish(id, trick: trick)
                } else if let trick {
                    // "Jump!": everyone does it, one after another.
                    for (i, fish) in game.fishInTank.enumerated() {
                        Task {
                            try? await Task.sleep(for: .seconds(Double(i) * 0.35))
                            doTrick(fish.id, trick: trick, now: .now)
                        }
                    }
                } else {
                    call = FishCall(point: SwimPath.home, start: .now, duration: 1.3, everyone: true)
                    for fish in game.fishInTank {
                        tracker.drawnCalls[fish.id] = (CGPoint(x: CGFloat.random(in: 0.4...0.6), y: CGFloat.random(in: 0.4...0.55)), .now)
                    }
                    toast = ("Everyone's coming!", .now.addingTimeInterval(3))
                }
            }
        }
    }

    private func callFish(_ id: Fish.ID, trick: Trick?) {
        let now = Date.now
        let current = tracker.designPoint(of: id) ?? SwimPath.home
        let target = CGPoint(x: CGFloat.random(in: 520...680), y: CGFloat.random(in: 360...440))
        let duration = max(1.0, SwimPath(from: current, to: target, start: now).duration)
        call = FishCall(fishID: id, point: target, facingLeft: target.x < current.x, start: now, duration: duration)
        tracker.drawnCalls[id] = (CGPoint(x: target.x / Theme.designSize.width, y: target.y / Theme.designSize.height), now)
        if let name = game.data.fish.first(where: { $0.id == id })?.name {
            tracker.say(id, FishTalk.called(name), interrupt: true)
        }
        if let trick {
            Task {
                try? await Task.sleep(for: .seconds(duration + 0.3))
                doTrick(id, trick: trick, now: .now)
            }
        }
    }

    // MARK: Blowing bubbles

    private func blowing(_ strength: Double, size: CGSize) {
        let now = Date.now
        guard blower.isOn, strength > 0.22, now.timeIntervalSince(lastBlowBubble) > 0.06 else { return }
        lastBlowBubble = now
        // All over the tank (it's wider than the screen), not just one spot.
        let wideW = size.width * tankWidth
        let x = CGFloat.random(in: wideW * 0.04...wideW * 0.96)
        let origin = CGPoint(x: x, y: CGFloat.random(in: size.height * 0.35...size.height * 0.9))
        tapBubbles.removeAll { now.timeIntervalSince($0.born) > $0.life }
        tapBubbles.append(TapBubble(origin: origin, born: now, radius: 5 + 12 * strength, drift: .random(in: -14...14),
                                    rise: origin.y * 0.9, life: 3))
        if now.timeIntervalSince(lastBlowCall) > 1.5 {
            lastBlowCall = now
            SoundPlayer.shared.play(.bubble, volume: 0.4)
            send(.bubbles(CGPoint(x: x / size.width * Theme.designSize.width, y: 420)))
        }
    }

    // MARK: Shaking the iPad

    private func deviceShaken() {
        guard screen == nil, !showAquaArt else { return }
        SoundPlayer.shared.play(.whoosh)
        send(.startle(nil))
        toast = ("Whoa! Shaking the tank scares the fish. Keep it steady!", .now.addingTimeInterval(4))
    }

    // MARK: - Feeding (the tank zooms out and the jar appears)

    private func startFeeding(size: CGSize? = nil) {
        withAnimation(.spring(duration: 0.5)) {
            zoom = 1
            pan = .zero
            feeding = true
        }
        jarX = 0
        feedNote = nil
    }

    private func stopFeeding() {
        withAnimation(.spring(duration: 0.5)) { feeding = false }
        // Fed and full: "What next? Make a plant or a rock!" (once the tank has
        // zoomed back, and only when there's room for something new).
        if makeIdeaPending {
            makeIdeaPending = false
            guard game.hasRoom, !(game.bubbles?.isBlank ?? true) else { return }
            Task {
                try? await Task.sleep(for: .seconds(0.8))
                withAnimation(.spring(duration: 0.4)) { showMakeIdea = true }
            }
        }
    }

    /// After a meal: the guide says what else there is to do, with one big
    /// green button straight into Aqua Art.
    private func makeIdeaCard(now: Date) -> some View {
        VStack(spacing: 18) {
            GuideSpeaker(kind: GuideKind(rawValue: guideCharacterRaw) ?? .turtle,
                         text: "Yum, everyone's full! What's next? Make a new plant, a rock or a little house for \(fishName) in Aqua Art!",
                         time: now.timeIntervalSinceReferenceDate, talking: false, size: 110, fontSize: 22)
                .frame(maxWidth: 560, alignment: .leading)
            HStack(spacing: 16) {
                Button("Later") {
                    withAnimation(.spring(duration: 0.3)) { showMakeIdea = false }
                }
                .buttonStyle(.chunkySecondary)
                GlossyPillButton(title: "Let's make!", symbol: "paintbrush.pointed.fill", height: 64) {
                    withAnimation(.spring(duration: 0.3)) { showMakeIdea = false }
                    openCreate()
                }
            }
        }
        .padding(26)
        .chunkyCard(cornerRadius: 30, shadow: 8)
    }

    @ViewBuilder
    private func feedingChrome(size: CGSize, now: Date) -> some View {
        // A meal, a snack (hungry between meals), or closed (nobody hungry).
        let window = game.feedWindow(now: now)
        let snack = window == .snack
        let meal: Meal? = { if case .meal(let m) = window { return m } else { return nil } }()
        let open = window != .closed
        let fishes = game.fishInTank
        let given = snack ? game.snackGiven : (meal.map { game.shakes(for: $0, now: now) } ?? 0)
        let x = jarX == 0 ? size.width * 0.6 : jarX

        ZStack {
            // What to do, top left.
            VStack(alignment: .leading, spacing: 8) {
                let bothDone = game.isDone(.breakfast, now: now) && game.isDone(.dinner, now: now)
                Text(snack ? "Snack time! Your fish are hungry"
                     : meal.map { "\($0.title) · \(game.mealCloses($0))" } ?? (bothDone ? "All full!" : "Not hungry right now"))
                    .font(Theme.font(26))
                    .fixedSize(horizontal: false, vertical: true)
                if open {
                    // Exactly how, step by step (it used to say only "shake it").
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Drag the jar to move it over the water", systemImage: "hand.draw.fill")
                        Label("Shake it side to side, or tap it", systemImage: "hand.tap.fill")
                        Label("One shake for each fish", systemImage: "fish.fill")
                    }
                    // Big and on yellow, so it's read before the child starts.
                    .font(Theme.font(19, .heavy))
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.sunshine.opacity(0.55)))
                    .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Your fish are full. \(game.nextMealText(now: now)). If they get hungry before then, the jar opens for a snack.")
                        .font(Theme.font(16, .bold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    ForEach(Array(fishes.enumerated()), id: \.element.id) { i, fish in
                        Label(fish.name, systemImage: i < given ? "checkmark.circle.fill" : "circle")
                            .font(Theme.font(15, .bold))
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(Capsule().fill(i < given ? Theme.mint : Theme.cream))
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                    }
                }
                if let note = feedNote {
                    Text(note.text)
                        .font(Theme.font(17, .bold))
                        .foregroundStyle(note.color)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: 400, alignment: .leading)
            .padding(18)
            .chunkyCard(cornerRadius: 24, shadow: 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, 24)
            .padding(.top, 24)

            // The jar, above the water: drag it side to side to shake, or tap it.
            FoodJar(open: open, shakeAge: now.timeIntervalSince(jarShakeAt))
                .frame(width: 110, height: 140)
                .position(x: x, y: 110)
                // A tap always shakes; dragging side to side shakes too.
                .onTapGesture { shake(size: size) }
                .simultaneousGesture(jarGesture(size: size))
                .accessibilityElement()
                .accessibilityLabel(open ? "Food jar" : "Food jar, closed")
                .accessibilityHint("Shakes out one pinch of food")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { shake(size: size) }

            if open {
                Text("Shake me!")
                    .font(Theme.font(16, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.ink))
                    .position(x: x, y: 196)
                    .allowsHitTesting(false)
            }

            // A hand shows how: grab the jar and shake it side to side
            // (shown until the first shake, and again if nothing happens for a bit).
            if open, given < fishes.count, now.timeIntervalSince(jarShakeAt) > 3 {
                GestureHand(motion: .swipe(from: CGPoint(x: x - 70, y: 118), to: CGPoint(x: x + 70, y: 118)),
                            time: now.timeIntervalSinceReferenceDate, size: 60)
                    .allowsHitTesting(false)
            }

            Button("Done") { stopFeeding() }
                .buttonStyle(.chunky)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.trailing, 28)
                .padding(.top, 28)
        }
    }

    private func jarGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let x = min(size.width - 80, max(80, value.location.x))
                jarX = x
                // A shake = the jar quickly changing direction twice.
                if let last = dragLastX {
                    let dx = x - last
                    if abs(dx) > 0.5 {
                        let direction: CGFloat = dx > 0 ? 1 : -1
                        if direction != dragDirection {
                            if dragTravel > 18 {
                                let now = Date.now
                                reversals.removeAll { now.timeIntervalSince($0) > 0.7 }
                                reversals.append(now)
                                if reversals.count >= 2 {
                                    reversals = []
                                    shake(size: size)
                                }
                            }
                            dragDirection = direction
                            dragTravel = 0
                        }
                        dragTravel += abs(dx)
                    }
                }
                dragLastX = x
            }
            .onEnded { _ in
                dragLastX = nil
                dragTravel = 0
            }
    }

    /// One shake: one pinch of food falls where the jar is.
    private func shake(size: CGSize) {
        let now = Date.now
        guard now.timeIntervalSince(lastShake) > 0.35 else { return }
        lastShake = now
        jarShakeAt = now
        let x = jarX == 0 ? size.width * 0.6 : jarX
        // The tank is zoomed out to 80% from the bottom: jar x → screen x in
        // the tank → where that is along the whole (long) tank.
        let screenX = (x - size.width / 2) / 0.8 + size.width / 2
        let wideW = size.width * tankWidth
        let alongTank = screenX - (wideTankOn ? scrollX : 0) + (wideW - size.width) / 2
        let designX = alongTank / wideW * Theme.designSize.width

        let result = game.shake(now: now)
        let fishes = game.fishInTank
        switch result {
        case .closed:
            feedNote = ("They're full! \(game.nextMealText(now: now)).", Theme.ink)
            return
        case .snackDone:
            SoundPlayer.shared.play(.shake)
            send(.food(designX: designX, flakes: 3, leftover: false))
            feedNote = ("Yum! A snack. Everyone's full now. Tap Done when they've finished.", Theme.leafDark)
            makeIdeaPending = true
        case .fed(let i):
            SoundPlayer.shared.play(.shake)
            send(.food(designX: designX, flakes: 3, leftover: false))
            if i + 1 < fishes.count {
                feedNote = ("One more shake for \(fishes[i + 1].name)!", Theme.ink)
            }
        case .allFed(let earned):
            SoundPlayer.shared.play(.shake)
            send(.food(designX: designX, flakes: 3, leftover: false))
            SoundPlayer.shared.play(.sparkle)
            feedNote = (earned > 0 ? "Everyone ate! +\(earned) stars. Tap Done when they've finished." : "Everyone ate! Tap Done when they've finished.", Theme.leafDark)
            makeIdeaPending = true
        case .overfed:
            SoundPlayer.shared.play(.shake)
            send(.food(designX: designX, flakes: 3, leftover: true))
            feedNote = ("Too much food! It sinks and makes the water dirty. Net it out in Aqua Care.", Theme.alertRed)
        }
    }

    // MARK: - Speech, hearts, ripples

    /// Each fish's words float next to that fish.
    @ViewBuilder
    private func speechLayer(size: CGSize, now: Date) -> some View {
        let lines = tracker.speech.filter { $0.value.until > now }
        ForEach(Array(lines.keys), id: \.self) { id in
            if let line = lines[id], let p = tracker.positions[id] {
                fishBubble(line.text, at: p, radius: tracker.radius[id] ?? 50, size: size)
            }
        }
        if let id = game.bubbles?.id, lines[id] == nil, let text = bubblesLine(now: now) {
            let p = tracker.positions[id] ?? size.fromDesign(600, 420)
            fishBubble(text, at: p, radius: tracker.radius[id] ?? 50, size: size)
        }
    }

    private func fishBubble(_ text: String, at p: CGPoint, radius: CGFloat, size: CGSize) -> some View {
        // Bubble above the fish, towards the middle of the screen.
        let onRight = p.x > size.width * 0.6
        let anchor = CGPoint(x: p.x + (onRight ? -radius * 0.3 : radius * 0.3), y: p.y - radius * 0.8)
        return Color.clear
            .frame(width: 1, height: 1)
            .overlay(alignment: onRight ? .bottomTrailing : .bottomLeading) {
                SpeechBubble(text: text, fontSize: 18, tailOnRight: onRight)
                    .frame(maxWidth: 300)
                    .fixedSize()
                    .offset(x: onRight ? 74 : -24)
            }
            .position(anchor)
            .transition(.opacity)
    }

    /// What Bubbles says about the story (other chatter comes from the tank).
    private func bubblesLine(now: Date) -> String? {
        if celebration(at: now) != nil {
            if let fish = game.data.fish.first(where: { $0.id == celebrating }), fish.kind != .bubbles {
                return nil
            }
            return "I love my new colours, \(game.childName)!"
        }
        if now < giggleUntil { return "Hee hee, bubbles!" }
        if game.bubbles?.isBlank ?? true { return "The rain washed my colours away!" }
        if now.timeIntervalSince(appeared) < 6 {
            let hour = Calendar.current.component(.hour, from: now)
            let greeting = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
            return "\(greeting), \(game.childName)!"
        }
        return nil
    }

    /// Seconds since a fish came back from Aqua Art (nil if not celebrating).
    private func celebration(at now: Date) -> Double? {
        let p = now.timeIntervalSince(celebrateStart)
        return p >= 0 && p < 4 ? p : nil
    }

    @ViewBuilder
    private func heartsLayer(size: CGSize, now: Date) -> some View {
        // After the jump-in from Aqua Art.
        if let p = celebration(at: now), p > 0.6 {
            let s = size.designScale
            let anchor = tracker.designPoint(of: celebrating ?? game.bubbles?.id) ?? SwimPath.home
            let rise = (p - 0.6) * 30
            let fade = p > 3 ? 1 - (p - 3) : 1
            ForEach(Array([(-50.0, -90.0, 1.2), (0, -120, 1.0), (50, -95, 1.1)].enumerated()), id: \.offset) { i, heart in
                HeartIcon(size: 30 * heart.2 * s)
                    .scaleEffect(1 + 0.08 * sin(p * 6 + Double(i)))
                    .position(size.fromDesign(anchor.x + heart.0, anchor.y + heart.1 - rise - Double(i) * 6))
                    .opacity(fade)
            }
        }
        // Little hearts from happy fish.
        ForEach(Array(tracker.hearts.enumerated()), id: \.offset) { _, heart in
            let age = now.timeIntervalSince(heart.born)
            if age < 1.6 {
                HeartIcon(size: 22)
                    .position(x: heart.point.x + 10 * sin(age * 5), y: heart.point.y - 50 * age)
                    .opacity(1 - age / 1.6)
            }
        }
    }

    // MARK: - Buttons, pills and bars

    /// The buttons over the tank: three equal buttons on each side, the
    /// profile (with Good Days) and the counters on top, and everything else
    /// behind "More". Two looks, picked in the Dev panel:
    /// - More button: More is the sixth button and opens a card beside it;
    /// - Bubble fan: a More bubble at the bottom fans the places out in an arc.
    private func chrome(size: CGSize, now: Date) -> some View {
        return ZStack {
            HStack(alignment: .center, spacing: 12) {
                Button { screen = .profile } label: { profilePill(now: now) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens your profile")
                    .guideTarget("profile")
                if voice.state == .listening || blower.isOn {
                    roundIconButton("stop.fill", label: "Stop", active: true) {
                        if voice.state == .listening { voice.stop() }
                        if blower.isOn { blower.stop() }
                    }
                    .transition(.scale.combined(with: .opacity))
                }
                Spacer(minLength: 12)
                statusBar
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.horizontal, 20)
            .padding(.top, 16)

            // "Just watch", right under your name. (Food is in Aqua Care now.)
            HStack(spacing: 14) {
                roundIconButton("eye.fill", label: "Just watch the tank") {
                    withAnimation { uiHidden = true }
                }
                .guideTarget("watch")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, 36)
            .padding(.top, 92)

            // Left, top to bottom: Themes, Aqua Care, My things.
            // (A theme aquarium has no feeding or cleaning: it's for making.)
            VStack(spacing: 18) {
                // 🎉 Themes: only a small dot when something new has opened. Never a pop-up.
                if game.themesUnlocked {
                    // Locked until My Tank has 3 fish, 2 plants and 2 decorations.
                    RingButton(title: "Themes", systemImage: game.themesOpen ? "party.popper.fill" : "lock.fill",
                               fill: Color(hex: 0xFFB36B),
                               badge: game.themesOpen && game.hasNewTheme ? "•" : nil) {
                        if game.themesOpen { showThemes = true } else { showThemesLocked = true }
                    }
                    .guideTarget("themes")
                }
                if !game.inThemeTank {
                    // Food, cleaning and today's to-do list are all inside Aqua Care.
                    RingButton(title: "Aqua Care", systemImage: "bubbles.and.sparkles.fill", fill: Theme.mint,
                               level: game.cleanLevel(now: now)) { screen = .care }
                        .guideTarget("care")
                }
                // A theme aquarium's one moment (⭐ Lights for Christmas).
                if game.inThemeTank, let creative = game.activeTheme?.creative {
                    RingButton(title: creative.momentTitle, systemImage: creative.momentSymbol, fill: Theme.sunshine) {
                        themeMomentAt = .now
                    }
                }
                RingButton(title: "My Creations", systemImage: "shippingbox.fill", fill: Color(hex: 0xC9C0F7),
                           level: roomLeft, badge: game.spaceUsed >= game.spaceTotal ? "Full" : nil) {
                    screen = .inventory
                }
                .guideTarget("things")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.leading, 20)
            .padding(.top, 120)
            .padding(.bottom, 100)   // room for the Play bubble in the corner

            // Right, top to bottom: Aqua Art, then Scrapbook.
            // (Missions are inside Aqua Care now: they're only caring jobs and food.)
            VStack(spacing: 18) {
                let blank = !game.inThemeTank && (game.bubbles?.isBlank ?? true)
                RingButton(title: "Aqua Art", systemImage: "paintbrush.pointed.fill", fill: Theme.pink,
                           badge: blank ? "!" : nil) { openCreate() }
                    .guideTarget("aquaArt")
                // Scrapbook, back where More was.
                RingButton(title: "Scrapbook", systemImage: "book.closed.fill", fill: Theme.paleWater) {
                    screen = .scrapbook
                }
                .guideTarget("scrapbook")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .padding(.trailing, 20)
            .padding(.top, 120)
            .padding(.bottom, 100)   // room for the Explore bubble in the corner

            VStack(spacing: 8) {
                if let hint = hintText(now: now) {
                    // Each new hint pops in (a fresh view per text), so the eye
                    // catches it: children were missing quiet ones.
                    HintChip(text: hint)
                        .id(hint)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
                micStatus
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 100)
            .allowsHitTesting(false)
            .animation(.spring(response: 0.4, dampingFraction: 0.6), value: hintText(now: now))

            if voice.offerButtons {
                tapToCall
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 150)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }

            // Placing something just made: one big green ✓.
            if placingArt != nil {
                GlossyCircleButton(symbol: "checkmark", tint: Color(hex: 0x4CC15A), size: 84, caption: "Done",
                                   label: "Keep it here", action: finishPlacing)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 30)
                    .transition(.scale.combined(with: .opacity))
            }

            // Zoomed in or out: one big "Fit" button puts the tank back to normal.
            if zoom > 1.02 || zoom < 0.98 {
                Button {
                    SoundPlayer.shared.play(.bubble, volume: 0.4)
                    resetZoom()
                } label: {
                    Label("Fit", systemImage: "arrow.up.left.and.down.right.and.arrow.up.right.and.down.left")
                        .font(Theme.font(20, .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 22)
                        .frame(height: 56)
                        .background(Capsule().fill(Theme.sunshine))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                        .background(Capsule().fill(Theme.ink).offset(y: 5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fit the tank to the screen")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 28)
                .transition(.scale.combined(with: .opacity))
            }

            // Tap anywhere else to close a corner fan.
            if openCorner != nil {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(.spring(duration: 0.3)) { openCorner = nil } }
                    .transition(.opacity)
            }
            // Bottom corners: two bubbles that fan their places out in a quarter circle.
            // Left: play with your fish right here. Right: go somewhere new.
            CornerFan(corner: .left, symbol: "hands.and.sparkles.fill", title: "Play", tint: Color(hex: 0x7FE0C4),
                      items: playItems, open: cornerBinding(.left))
                .guideTarget("playFan")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(.leading, 20)
                .padding(.bottom, 16)
            CornerFan(corner: .right, symbol: "map.fill", title: "Explore", tint: Color(hex: 0xFFB36B),
                      items: exploreItems, open: cornerBinding(.right))
                .guideTarget("exploreFan")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 20)
                .padding(.bottom, 16)
        }
    }

    /// Bottom left, "Play": things to do with your fish right here.
    private var playItems: [MoreItem] {
        [
            MoreItem(symbol: "mic.fill", title: "Call a fish") { callByName() },
            MoreItem(symbol: "wind", title: "Blow bubbles") { Task { await blower.start() } },
            MoreItem(symbol: "arkit", title: "In my room") { showAR = true },
        ]
    }

    /// Bottom right, "Explore": places to go.
    private var exploreItems: [MoreItem] {
        [
            // A photo with my fish (in place of My story).
            MoreItem(symbol: "camera.fill", title: "Photo") { showBooth = true },
            MoreItem(symbol: "figure.open.water.swim", title: "Dive in") { screen = .dive },
        ]
    }

    /// Only one corner fan open at a time.
    private func cornerBinding(_ corner: CornerFan.Corner) -> Binding<Bool> {
        Binding(get: { openCorner == corner },
                set: { openCorner = $0 ? corner : nil })
    }

    @ViewBuilder
    private var micStatus: some View {
        switch voice.state {
        case .listening:
            HintChip(text: voice.transcript.isEmpty ? "Listening… say a fish's name! (\"Bubbles, spin!\")" : "“\(voice.transcript)”")
        case .failed(let message):
            // (With the tap-to-call buttons, the message shows inside that panel.)
            if !voice.offerButtons { HintChip(text: message) }
        default:
            if blower.isOn {
                HStack(spacing: 10) {
                    Text(blower.failed ?? "Blow into the mic!").font(Theme.font(17, .bold))
                    ProgressView(value: blower.strength).tint(Theme.sunshine).frame(width: 120)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 7)
                .background(Capsule().fill(Theme.ink.opacity(0.85)))
            } else if let failed = blower.failed {
                HintChip(text: failed)
            }
        }
    }

    /// When talking doesn't work: call a fish (or do a trick) by tapping.
    private var tapToCall: some View {
        VStack(spacing: 10) {
            if case .failed(let message) = voice.state {
                Text(message)
                    .font(Theme.font(16, .bold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 640)
            }
            HStack(spacing: 8) {
                Text("Call:").font(Theme.font(17, .bold))
                ForEach(game.fishInTank) { fish in
                    Button(fish.name) {
                        callFish(fish.id, trick: nil)
                        voice.reset()
                    }
                    .buttonStyle(CallChipStyle(fill: Theme.sunshine))
                }
            }
            HStack(spacing: 8) {
                Text("Everyone:").font(Theme.font(17, .bold))
                ForEach(Trick.allCases) { trick in
                    Button {
                        for (i, fish) in game.fishInTank.enumerated() {
                            Task {
                                try? await Task.sleep(for: .seconds(Double(i) * 0.35))
                                doTrick(fish.id, trick: trick, now: .now)
                            }
                        }
                        voice.reset()
                    } label: {
                        Label(trick.title, systemImage: trick.systemImage)
                    }
                    .buttonStyle(CallChipStyle(fill: Theme.mint))
                }
                Button { voice.reset() } label: { Image(systemName: "xmark") }
                    .buttonStyle(CallChipStyle(fill: Theme.cream))
                    .accessibilityLabel("Close")
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(14)
        .chunkyCard(cornerRadius: 24, shadow: 6)
    }

    private func profilePill(now: Date) -> some View {
        HStack(spacing: 10) {
            AvatarView(avatar: game.data.avatar, name: game.childName, size: 50)
            VStack(alignment: .leading, spacing: 1) {
                Text(game.childName).font(Theme.font(20))
                // Good Days live here now (no bar across the bottom).
                HStack(spacing: 6) {
                    Image(systemName: "star.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.amber)
                    Text("\(game.data.goodDays) Good Days").font(Theme.font(13, .bold))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(game.data.goodDays) Good Days")
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 7)
        .padding(.trailing, 22)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(Capsule().fill(Theme.ink).offset(y: 5))
        .accessibilityElement(children: .combine)
    }

    /// Stars and the streak, in ONE capsule (less to look at).
    private var statusBar: some View {
        HStack(spacing: 16) {
            statusItem(game.data.stars, "stars") { StarIcon() }
            statusItem(game.data.streak, "day streak") {
                Image(systemName: "flame.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.coral)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 8)
        .padding(.trailing, 18)
        .padding(.vertical, 5)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(Capsule().fill(Theme.ink).offset(y: 5))
        .animation(.spring(duration: 0.4), value: game.data.stars)
    }

    private func statusItem<Icon: View>(_ value: Int, _ label: String, @ViewBuilder icon: () -> Icon) -> some View {
        HStack(spacing: 6) {
            icon().frame(width: 32, height: 32)
            Text("\(value)")
                .font(Theme.font(22))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }

    /// Room left in the tank, 0…1 (for the ring round Inventory).
    private var roomLeft: Double {
        let total = max(1, game.spaceTotal)
        return max(0, Double(total - game.spaceUsed) / Double(total))
    }

    private func roundIconButton(_ systemImage: String, label: String, active: Bool = false,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) { roundIcon(systemImage, active: active) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }

    /// The small round button look (58 pt: above Apple's 44 pt minimum).
    private func roundIcon(_ systemImage: String, active: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(active ? .white : Theme.ink)
            .symbolEffect(.variableColor.iterative, isActive: active)
            .frame(width: 58, height: 58)
            .background(Circle().fill(active ? Theme.alertRed : Theme.cream))
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
            .background(Circle().fill(Theme.ink).offset(y: 5))
            .contentShape(Circle())
    }

    /// "Just watch" mode: only a way back, and a camera to snap the tank.
    private func watchModeButtons(size: CGSize) -> some View {
        VStack(spacing: 14) {
            roundIconButton("eye.slash.fill", label: "Show buttons again") {
                withAnimation { uiHidden = false; tableView = false }
            }
            roundIconButton("camera.fill", label: "Snap a picture of the tank for the Scrapbook") {
                snapTank(size: size)
            }
            roundIconButton("cube.transparent.fill", label: "See the whole tank on its table") {
                withAnimation(.spring(duration: 0.5)) { tableView = true }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.leading, 50)
        .padding(.top, 30)
    }

    private func hintText(now: Date) -> String? {
        // A little longer than each message asks for: children read slowly.
        if let toast, now < toast.until.addingTimeInterval(2.5) { return toast.text }
        if placingArt != nil { return "✋ Hold it and drag it anywhere. Tap ✓ when it looks right!" }
        // While the guide is talking, she's the only one giving instructions.
        if showHomeIntro || showHungryIntro(now: now) || showTour { return nil }
        // "Play time!" is showing up there: one message at a time.
        if guiding && now < playBreakUntil { return nil }
        // A theme aquarium: just an idea to start with, while it's empty.
        if game.inThemeTank {
            guard let theme = game.activeTheme, game.currentTank.isEmpty else { return nil }
            if theme.creative != nil { return "\(theme.emoji) Tap Aqua Art and make something for \(theme.name)!" }
            return "\(theme.emoji) Tap Aqua Art: \(theme.prompts[.fish] ?? "make something!")"
        }
        if game.bubbles?.isBlank ?? true { return "Tap Aqua Art to paint \(fishName)!" }
        if isNight(now) { return "Shh… the fish are sleeping. See you at breakfast!" }
        if let meal = game.currentMeal(now: now), !game.isDone(meal.mission, now: now) {
            return "\(meal.title) time! Tap Aqua Care to feed your fish"
        }
        if game.feedWindow(now: now) == .snack { return "\(fishName) is hungry! Tap Aqua Care for a snack" }
        if game.cleanLevel(now: now) < 0.4 { return "The water is getting cloudy… tap Aqua Care to clean it!" }
        if !game.data.trickHintSeen, now.timeIntervalSince(appeared) > 8 { return "Double-tap a fish to see a trick!" }
        if game.playTapsToday(now: now) < GameRules.playTapsNeeded { return "Tap the water and \(fishName) swims to you" }
        return nil
    }

    // MARK: - Snap the tank (for the Scrapbook)

    /// Draws the tank as a picture: the water, plants, decorations, and each
    /// fish (as the child painted it) where it is right now.
    private func snapTank(size: CGSize) {
        SoundPlayer.shared.play(.camera)
        flashAt = .now
        let fishes = game.fishInTank
        let picture = ZStack {
            TankBackdrop(style: .plain, time: 0, sand: game.data.tankLook.sand.color,
                         sandShape: game.data.tankLook.sandShape, aquariumWalls: true,
                         floorDepth: game.data.tankLook.depthScale)
            // The rock picked when building the tank, drawn the same as there.
            DecorLayer(decor: game.data.decor.filter { $0.kind != game.data.tankLook.starterRock?.decor }, size: size)
            if let rock = game.data.tankLook.starterRock { StarterRockLayer(rock: rock, size: size, sandShape: game.data.tankLook.sandShape) }
            PlantsLayer(plants: game.data.plants.filter(\.isInTank), size: size, time: 0)
            TankArtLayer(art: game.data.art, size: size)
            ForEach(fishes) { fish in
                if let p = tracker.positions[fish.id] {
                    let k = tracker.depthScale[fish.id] ?? 1
                    FishPortrait(fish: fish, width: 270 * 0.6 * size.designScale * k)
                        .scaleEffect(x: tracker.facingLeft[fish.id] == true ? -1 : 1, y: 1)
                        .position(p)
                }
            }
            Text("\(game.childName)'s tank · \(Date.now.formatted(date: .abbreviated, time: .omitted))")
                .font(Theme.font(22))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Capsule().fill(.white.opacity(0.85)))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(20)
        }
        .frame(width: size.width, height: size.height)
        .environment(game)

        let renderer = ImageRenderer(content: picture)
        renderer.scale = 2
        if let image = renderer.uiImage, let jpeg = image.jpegData(compressionQuality: 0.85) {
            game.addPhoto(jpeg, title: "My tank today")
            toast = ("Snap! Your tank is in the Scrapbook.", .now.addingTimeInterval(3))
        }
    }

    // MARK: - Hold a finger on the glass: a fish comes to kiss it

    private func holdGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !feeding else { return }
                // Carrying something: it follows the finger.
                if let carrying {
                    carryOffset = CGSize(width: value.location.x - carrying.start.x, height: value.location.y - carrying.start.y)
                    return
                }
                if let start = holdStart {
                    // A finger that moves is swiping the tank, not holding the glass:
                    // stop, and don't start again until it's lifted. (Restarting here
                    // made a fish keep coming back and wiggle in one place.)
                    if !holdMoved, hypot(value.location.x - start.point.x, value.location.y - start.point.y) > 14 {
                        holdMoved = true
                        holdTask?.cancel()
                        holdTask = nil
                        pickTask?.cancel()
                    }
                } else {
                    holdStart = (value.location, .now)
                    if let item = tankItem(at: value.location, size: size) {
                        // Holding a plant or decoration: after a moment it lifts up to be moved.
                        let point = value.location
                        pickTask?.cancel()
                        pickTask = Task {
                            try? await Task.sleep(for: .seconds(0.45))
                            guard !Task.isCancelled, !holdMoved, holdStart != nil else { return }
                            carryOffset = .zero
                            carryScale = 1
                            carrySize = size
                            withAnimation(.spring(duration: 0.25)) { carrying = (item, point) }
                            SoundPlayer.shared.play(.bubble, volume: 0.5)
                            toast = ("Drag it anywhere. Pinch to make it bigger or smaller.", .now.addingTimeInterval(3))
                        }
                    } else {
                        startHold(at: value.location, size: size)
                    }
                }
            }
            .onEnded { _ in
                endHold()
                holdMoved = false
            }
    }

    private func startHold(at point: CGPoint, size: CGSize) {
        holdTask?.cancel()
        holdTask = Task {
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled, !isNight(.now), tracker.fish(at: point) == nil else { return }
            // The friendliest fish nearby comes over.
            let finger = CGPoint(x: point.x / size.width * Theme.designSize.width,
                                 y: point.y / size.height * Theme.designSize.height)
            let friendly = game.fishInTank.filter { $0.traits.patience == nil }
            let pool = friendly.isEmpty ? game.fishInTank : friendly
            guard let fish = pool.min(by: { distance(of: $0.id, to: point) < distance(of: $1.id, to: point) }) else { return }
            var round = 0
            // (At most ~12 seconds, in case the finger-lift is never reported.)
            while !Task.isCancelled && round < 24 {
                if round % 6 == 0 {
                    let current = tracker.designPoint(of: fish.id) ?? SwimPath.home
                    let facingLeft = finger.x < current.x
                    call = FishCall(fishID: fish.id, point: SwimPath.target(forFinger: finger, facingLeft: facingLeft),
                                    facingLeft: facingLeft, start: .now, duration: round == 0 ? 0.9 : 0.4)
                }
                if round == 2 { tracker.say(fish.id, ["Mwah!", "Hello, finger!", "Nibble nibble!"].randomElement()!, interrupt: true) }
                if round >= 2 {
                    send(.nuzzle(fish.id))
                    ripples.append(Ripple(center: point, born: .now))
                    SoundPlayer.shared.play(.bubble, volume: 0.35)
                }
                round += 1
                try? await Task.sleep(for: .seconds(0.5))
            }
        }
    }

    private func endHold() {
        holdTask?.cancel()
        holdTask = nil
        holdStart = nil
        pickTask?.cancel()
        pickTask = nil
        putDown()
    }

    // MARK: - Moving plants and decorations by hand

    /// The plant, decoration or drawing under a finger (tank points), front-most first.
    private func tankItem(at p: CGPoint, size: CGSize) -> TankItemID? {
        let k = size.designScale
        var best: (TankItemID, CGFloat)?
        func consider(_ id: TankItemID, _ rect: CGRect, depth: CGFloat) {
            guard rect.insetBy(dx: -10, dy: -10).contains(p), depth > (best?.1 ?? -.infinity) else { return }
            best = (id, depth)
        }
        for plant in game.data.plants where plant.isInTank {
            let placed = PlantsLayer.placement(of: plant)
            let s = k * placed.scale
            let base = size.fromDesign(placed.x, placed.y)
            // The leafy part, not the empty box round it.
            let rect = CGRect(x: base.x - PlantView.box.width * s * 0.3, y: base.y + PlantView.box.minY * s * 0.85,
                              width: PlantView.box.width * s * 0.6, height: -PlantView.box.minY * s * 0.85)
            consider(.plant(plant.id), rect, depth: placed.y)
        }
        for item in game.data.decor where item.inTank && item.kind != game.data.tankLook.starterRock?.decor {
            let placed = DecorLayer.placement(of: item)
            let c = size.fromDesign(placed.x, placed.y)
            let f = placed.size * k
            consider(.decor(item.id), CGRect(x: c.x - f / 2, y: c.y - f / 2, width: f, height: f), depth: placed.y)
        }
        for item in game.data.art where item.inTank {
            let placed = TankArtLayer.placement(of: item)
            let foot = size.fromDesign(placed.x, placed.y)
            let h = item.height * k * placed.scale
            let w = h * CGFloat(item.outline == nil ? item.aspect : 0.85)
            consider(.art(item.id), CGRect(x: foot.x - w / 2, y: foot.y - h, width: w, height: h), depth: placed.y)
        }
        return best?.0
    }

    /// Let go: it stays where it was put (and at its new size).
    private func putDown() {
        guard let carrying else { return }
        let size = carrySize
        let dx = carryOffset.width / max(1, size.width) * Theme.designSize.width
        let dy = carryOffset.height / max(1, size.height) * Theme.designSize.height
        let scale = Double(carryScale)
        switch carrying.item {
        case .plant(let id):
            if let plant = game.data.plants.first(where: { $0.id == id }) {
                let p = PlantsLayer.placement(of: plant)
                game.move(carrying.item, to: CGPoint(x: p.x + dx, y: min(820, max(600, p.y + dy))), scale: (plant.place?.scale ?? 1) * scale)
            }
        case .decor(let id):
            if let item = game.data.decor.first(where: { $0.id == id }) {
                let p = DecorLayer.placement(of: item)
                game.move(carrying.item, to: CGPoint(x: p.x + dx, y: min(810, max(560, p.y + dy))), scale: (item.place?.scale ?? 1) * scale)
            }
        case .art(let id):
            if let item = game.data.art.first(where: { $0.id == id }) {
                let p = TankArtLayer.placement(of: item)
                game.move(carrying.item, to: CGPoint(x: p.x + dx, y: min(825, max(620, p.y + dy))), scale: (item.place?.scale ?? 1) * scale)
            }
        }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            self.carrying = nil
            carryOffset = .zero
            carryScale = 1
        }
        SoundPlayer.shared.play(.glass, volume: 0.4)
    }

    private func distance(of id: Fish.ID, to point: CGPoint) -> CGFloat {
        guard let p = tracker.positions[id] else { return .infinity }
        return hypot(p.x - point.x, p.y - point.y)
    }

    // MARK: - Screens and pop-ups

    @ViewBuilder
    private func destination(_ s: HomeScreen) -> some View {
        switch s {
        case .feed: EmptyView()
        case .care: AquaCareView(onGo: go).featureIntro(.care)
        // No Missions screen: today's missions open inside Aqua Care.
        case .missions: AquaCareView(onGo: go, startOnToday: true).featureIntro(.care)
        case .inventory: InventoryView(onGo: go, onAquaArt: openAquaArt, onEdit: openEdit).featureIntro(.inventory)
        case .scrapbook: ScrapbookView().featureIntro(.scrapbook)
        case .profile: ProfileView().featureIntro(.profile)
        case .story: StoryBook().featureIntro(.story)
        case .dive: DiveView().featureIntro(.dive)
        }
    }

    /// From one screen to another; nil goes back to the tank to play.
    private func go(_ next: HomeScreen?) {
        if next == .feed {
            screen = nil
            Task {
                try? await Task.sleep(for: .seconds(0.6))
                startFeeding()
            }
        } else if let next {
            screen = next
        } else {
            screen = nil
            toast = ("Tap the water \(GameRules.playTapsNeeded) times to play with \(fishName)!", .now.addingTimeInterval(4))
        }
    }

    /// Something made before, opened in Aqua Art to change it (from My things).
    private func openEdit(_ edit: ArtEdit) {
        screen = nil
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            editing = edit
            showAquaArt = true
        }
    }

    /// Aqua Art from another screen: close that one first.
    private func openAquaArt() {
        screen = nil
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            openCreate()
        }
    }

    /// The Aqua Art button: white Bubbles goes straight to colouring (the
    /// story); otherwise "What shall we make?" pops up over the tank.
    private func openCreate() {
        if game.inThemeTank, game.activeTheme?.discovery != nil {
            showDiscover = true
        } else if game.inThemeTank {
            showCreateMenu = true
        } else if game.bubbles?.isBlank ?? true {
            showAquaArt = true
        } else {
            showCreateMenu = true
        }
    }

    /// Back from Aqua Art with a new plant: a seed falls in, it sprouts, and
    /// every fish swims over to look at it.
    private func plantedNewPlant(_ kind: PlantKind, earned: Int) {
        showAquaArt = false
        growingPlant = (kind, .now.addingTimeInterval(0.5))

        let spot = PlantsLayer.spot(for: kind)
        let area = SwimPath.swimArea
        let to = CGPoint(x: min(max(spot.x + 120, area.minX), area.maxX),
                         y: min(max(spot.y - 230, area.minY), area.maxY))
        call = FishCall(point: to, facingLeft: spot.x < to.x, start: .now.addingTimeInterval(1.2),
                        duration: 1.4, everyone: true)
        giggleUntil = .now.addingTimeInterval(3.5)

        let reward = earned > 0 ? " +\(earned) stars" : ""
        let note = takeDiscovery() ?? "Your \(kind.title.lowercased()) is growing in the tank!"
        toast = ("\(note)\(reward)", .now.addingTimeInterval(4))
    }

    /// Discover & Build: the thing just made gets its ✓; returns "🦚 Your own
    /// Himalayan monal! 3 of 10 made" (nil when nothing was being discovered).
    private func takeDiscovery() -> String? {
        defer { pendingDiscovery = nil }
        guard let thing = pendingDiscovery, let discovery = game.activeTheme?.discovery else { return nil }
        game.markDiscovered(thing)
        let made = game.madeCount(discovery)
        let total = discovery.things.count
        return made >= total ? "\(thing.picture) \(discovery.allDone)"
            : "\(thing.picture) \(thing.yourOwn.capitalisedFirst)! \(made) of \(total) made"
    }

    /// Back from Aqua Art with a decoration, or a plant the child drew.
    private func madeTankArt(earned: Int) {
        showAquaArt = false
        giggleUntil = .now.addingTimeInterval(3)
        let reward = earned > 0 ? " +\(earned) stars" : ""
        let note = takeDiscovery()
        // New: it appears in the middle of what you're looking at. Hold it to
        // drag it anywhere (back, middle, front, left, right), then ✓.
        if let id = game.takeLastMadeArt(), let item = game.data.art.first(where: { $0.id == id }) {
            let wide = screenWidth * tankWidth
            let shift = feeding || !wideTankOn ? 0 : scrollX
            let x = (wide / 2 - shift) / max(1, wide) * Theme.designSize.width
            game.move(.art(id), to: CGPoint(x: x, y: item.row.baseY), scale: item.place?.scale ?? 1)
            placedReward = reward
            placedNote = note
            withAnimation(.spring(duration: 0.3)) { placingArt = id }
        } else {
            toast = ("\(note ?? "It's in your tank!")\(reward)", .now.addingTimeInterval(4))
        }
    }

    /// ✓: it stays where it is.
    private func finishPlacing() {
        SoundPlayer.shared.play(.yay, volume: 0.5)
        withAnimation(.spring(duration: 0.3)) { placingArt = nil }
        // …and that it can always be moved again (children didn't know).
        let reward = placedReward.isEmpty ? "" : "\(placedReward)."
        toast = ("\(placedNote ?? "It's in your tank!")\(reward) Any time, hold a plant or decoration to move it.", .now.addingTimeInterval(6))
        placedNote = nil
    }

    /// A Good Day or home job to celebrate, else the "Good morning!" card.
    @ViewBuilder
    private func popups(now: Date) -> some View {
        if let celebration = game.celebrations.first {
            ZStack {
                Color.black.opacity(0.3).ignoresSafeArea()
                CelebrationCard(celebration: celebration) {
                    withAnimation(.spring(duration: 0.4)) { game.dismissCelebration() }
                }
            }
            .transition(.opacity)
            .onAppear { SoundPlayer.shared.play(.yay) }
        } else if showWelcome(now: now) {
            ZStack {
                Color.black.opacity(0.3).ignoresSafeArea()
                    .onTapGesture { closeWelcome() }
                WelcomeCard(onGo: {
                    closeWelcome()
                    screen = .missions
                }, onLater: closeWelcome)
            }
            .transition(.opacity)
        } else if showMakeIdea && screen == nil && !showAquaArt && !feeding {
            ZStack {
                Color.black.opacity(0.3).ignoresSafeArea()
                    .onTapGesture { withAnimation { showMakeIdea = false } }
                makeIdeaCard(now: now)
            }
            .transition(.opacity)
        }
    }

    /// Where Bubbles is on screen (the tank is wider than the screen and scrolls).
    private func bubblesOnScreen(tank: CGSize, screen: CGSize) -> CGPoint? {
        guard let id = game.bubbles?.id, let p = tracker.positions[id] else { return nil }
        return CGPoint(x: p.x - (tank.width - screen.width) / 2 + scrollX, y: p.y)
    }

    /// After colouring Bubbles: he's hungry, the guide points at Food.
    /// (Waits for his happy spin after Aqua Art to finish.)
    private func showHungryIntro(now: Date) -> Bool {
        let base = game.data.homeIntroDone && !game.data.feedIntroDone && !(game.bubbles?.isBlank ?? true)
            && !showAquaArt && screen == nil && !feeding
        // Once the guide has started, she stays (a poke making Bubbles giggle
        // used to hide her mid-sentence while her voice carried on).
        if hungryIntroStarted { return base }
        return base && now >= giggleUntil && game.celebrations.isEmpty && now >= playBreakUntil
    }

    /// After the first meal: a short tour of every button on the home screen.
    private var showTour: Bool {
        game.data.feedIntroDone && !game.data.tourDone && game.data.lastFed != nil
            && !showAquaArt && screen == nil && !feeding && !uiHidden && game.celebrations.isEmpty
            && Date.now >= playBreakUntil
    }

    /// Still being guided (first days): play time shows a little note, and
    /// there's always a way to skip the whole guide.
    private var guiding: Bool {
        !game.data.tourDone && !(game.bubbles?.isBlank ?? true) && game.data.homeIntroDone
            && !showAquaArt && screen == nil && !feeding
    }

    @ViewBuilder
    private func guideBreakChrome(now: Date) -> some View {
        if guiding {
            // "Play time!" in the middle; Skip the guide off to the top right,
            // where it never covers the guide's words or the hints.
            ZStack(alignment: .top) {
                if now < playBreakUntil {
                    Text("Play time! Tap the water, poke your fish, have fun 🫧")
                        .font(Theme.font(17, .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(Capsule().fill(Theme.lemon))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                        .allowsHitTesting(false)
                }
                Button {
                    // Skip the whole guide: straight to playing.
                    withAnimation(.easeOut(duration: 0.3)) {
                        if !game.data.feedIntroDone { game.finishFeedIntro() }
                        game.finishTour()
                        playBreakUntil = .distantPast
                    }
                } label: {
                    Label("Skip the guide", systemImage: "forward.fill")
                        .font(Theme.font(16, .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Capsule().fill(Theme.cream))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 28)
            }
            .padding(.top, 86)
            .transition(.opacity)
        }
    }

    /// The first look at the tank after building it (Bubbles still white).
    private var showHomeIntro: Bool {
        !game.data.homeIntroDone && (game.bubbles?.isBlank ?? false)
            && !showAquaArt && screen == nil && !feeding
    }

    private func showWelcome(now: Date) -> Bool {
        !(game.bubbles?.isBlank ?? true) && !game.today(now: now).welcomed
            && screen == nil && !showAquaArt && !isNight(now)
            // Never on top of the guide: one thing at a time.
            && game.data.tourDone && !showHungryIntro(now: now) && !feeding
    }

    private func closeWelcome() {
        withAnimation(.easeOut(duration: 0.25)) { game.markWelcomed() }
    }
}

// MARK: - Swimming to the child's finger

/// A smooth swim from one spot to another, in the prototype's 1194 × 834 space.
struct SwimPath {
    var from: CGPoint
    var to: CGPoint
    var start: Date
    /// Longer trips take longer, but never too slow or too fast for a child.
    var duration: Double {
        min(1.6, max(0.6, hypot(to.x - from.x, to.y - from.y) / 420))
    }

    /// Bubbles' resting spot in the middle of the tank.
    static let home = CGPoint(x: 600, y: 400)
    static let resting = SwimPath(from: home, to: home, start: .distantPast)
    /// His mouth, measured from the centre of his drawing (facing right),
    /// at the tank's fish size.
    static let mouth = CGPoint(x: 59, y: 21)
    /// He stays in open water, clear of the rails and the sand.
    static let swimArea = CGRect(x: 170, y: 190, width: 854, height: 450)

    func point(at now: Date) -> CGPoint {
        let p = min(1, max(0, now.timeIntervalSince(start) / duration))
        let e = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2 // ease in-out
        return CGPoint(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e)
    }

    /// Where Bubbles' centre should go so his mouth reaches the finger.
    static func target(forFinger finger: CGPoint, facingLeft: Bool) -> CGPoint {
        let x = finger.x - (facingLeft ? -mouth.x : mouth.x)
        let y = finger.y - mouth.y
        return CGPoint(x: min(max(x, swimArea.minX), swimArea.maxX),
                       y: min(max(y, swimArea.minY), swimArea.maxY))
    }
}

// MARK: - Bubbles and ripples

struct TapBubble: Identifiable {
    let id = UUID()
    let origin: CGPoint
    let born: Date
    let radius: CGFloat
    let drift: CGFloat
    var rise: CGFloat = 260
    var life: TimeInterval = 2
}

private struct TapBubblesLayer: View {
    let bubbles: [TapBubble]
    let now: Date

    var body: some View {
        // Tiled: the tank can be wider than one Canvas may be.
        TiledCanvas { context, _ in
            for b in bubbles {
                let age = now.timeIntervalSince(b.born)
                guard age >= 0, age < b.life else { continue }
                let p = age / b.life
                let r = b.radius * (0.4 + 0.7 * min(1, p * 3))
                let center = CGPoint(x: b.origin.x + b.drift * sin(p * .pi * 2), y: b.origin.y - b.rise * p)
                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                let opacity = p < 0.15 ? p / 0.15 : 1 - (p - 0.15) / 0.85
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.28 * opacity)))
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)), lineWidth: 2.5)
                let shine = CGRect(x: center.x - r * 0.45, y: center.y - r * 0.55, width: r * 0.35, height: r * 0.35)
                context.fill(Path(ellipseIn: shine), with: .color(.white.opacity(opacity)))
            }
        }
    }
}

/// A finger on the glass: a little ring spreads out.
struct Ripple {
    let center: CGPoint
    let born: Date
}

private struct RipplesLayer: View {
    let ripples: [Ripple]
    let now: Date

    var body: some View {
        TiledCanvas { context, _ in
            for ripple in ripples {
                let age = now.timeIntervalSince(ripple.born)
                guard age >= 0, age < 0.6 else { continue }
                let p = age / 0.6
                let r = 10 + 50 * p
                let rect = CGRect(x: ripple.center.x - r, y: ripple.center.y - r, width: r * 2, height: r * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.8 * (1 - p))), lineWidth: 3)
            }
        }
    }
}

private struct HeartIcon: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: size, weight: .black))
            .foregroundStyle(Theme.blush)
            .overlay(Image(systemName: "heart").font(.system(size: size, weight: .black)).foregroundStyle(Theme.ink))
    }
}

/// The food jar for feeding time. It wiggles when shaken.
private struct FoodJar: View {
    let open: Bool
    let shakeAge: TimeInterval

    var body: some View {
        let wiggle = shakeAge < 0.4 ? sin(shakeAge * 40) * 14 * (1 - shakeAge / 0.4) : 0
        VStack(spacing: 0) {
            // The jar with flakes inside.
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.white.opacity(0.75))
                VStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { row in
                        HStack(spacing: 5) {
                            ForEach(0..<4, id: \.self) { col in
                                Circle()
                                    .fill([Theme.coral, Theme.sunshine, Theme.leaf, Theme.coral][(row + col) % 4])
                                    .frame(width: 9, height: 9)
                            }
                        }
                    }
                }
                .padding(.top, 16)
                Text("FOOD")
                    .font(Theme.font(14, .heavy))
                    .padding(.horizontal, 8)
                    .background(Capsule().fill(Theme.lemon))
                    .offset(y: -32)
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.ink, lineWidth: 4))
            .frame(width: 100, height: 112)
            // The shaker lid, facing the water (grey when the meal is closed).
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(open ? Theme.coral : Theme.ink.opacity(0.5))
                .overlay(HStack(spacing: 7) { ForEach(0..<4, id: \.self) { _ in Circle().fill(Theme.ink).frame(width: 6, height: 6) } })
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                .frame(width: 78, height: 22)
        }
        .rotationEffect(.degrees(wiggle), anchor: .top)
        .shadow(color: .black.opacity(0.2), radius: 4, y: 4)
    }
}

/// Notices when the iPad is shaken.
private struct ShakeDetector: UIViewControllerRepresentable {
    var onShake: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.onShake = onShake
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onShake = onShake
        if !controller.isFirstResponder {
            Task { @MainActor in controller.becomeFirstResponder() }
        }
    }

    final class Controller: UIViewController {
        var onShake: () -> Void = {}
        override var canBecomeFirstResponder: Bool { true }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
        }

        override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
            if motion == .motionShake { onShake() }
        }
    }
}

#Preview(traits: .landscapeLeft) {
    let state = GameState(store: .inMemory())
    state.setName("Aarav")
    return HomeView().environment(state)
}

/// A small rounded button for the tap-to-call panel.
private struct CallChipStyle: ButtonStyle {
    var fill: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(16, .bold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(height: 42)
            .background(Capsule().fill(fill))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
    }
}

/// A fish leaping out of the aquarium: up over the rim, above the lid, and
/// a splash back into the water. Drawn over everything, in screen points.
struct HomeLeap {
    static let duration: Double = 1.7

    let fish: Fish
    let start: Date
    /// Where it left the water, and the top of the tank on screen.
    let from: CGPoint
    let rimTop: CGFloat
    let tankHeight: CGFloat
    /// How far sideways it flies.
    let dx: CGFloat
    /// How zoomed out the tank is (the fish is drawn that small).
    let scale: CGFloat

    func view(at date: Date) -> some View {
        let t = min(1, max(0, date.timeIntervalSince(start) / Self.duration))
        let land = CGPoint(x: from.x + dx, y: rimTop + tankHeight * 0.35)
        let peak = rimTop - 120
        // A curve whose top is above the lid.
        let ctrlY = 2 * peak - (from.y + land.y) / 2
        let u = 1 - t
        let y = u * u * from.y + 2 * u * t * ctrlY + t * t * land.y
        let x = from.x + dx * t
        let slope = 2 * u * (ctrlY - from.y) + 2 * t * (land.y - ctrlY)
        let angle = atan2(slope, dx) * 180 / .pi
        return FishPortrait(fish: fish, width: max(60, 130 * scale))
            .scaleEffect(x: dx >= 0 ? 1 : -1)
            .rotationEffect(.degrees(dx >= 0 ? angle : angle + 180))
            .position(x: x, y: y)
            .overlay {
                // Splashes where it leaves and where it lands.
                ForEach(0..<2, id: \.self) { i in
                    let at = i == 0 ? CGPoint(x: from.x, y: rimTop + 6) : CGPoint(x: land.x, y: rimTop + 6)
                    let age = i == 0 ? t : t - 0.8
                    if age > 0 && age < 0.3 {
                        let k = age / 0.3
                        Ellipse().strokeBorder(.white, lineWidth: 4)
                            .frame(width: 40 + 90 * k, height: 14 + 20 * k)
                            .opacity(1 - k)
                            .position(at)
                    }
                }
            }
    }
}

import SwiftUI

/// The aquarium home screen. Care on the left, "my stuff" on the right,
/// Bubbles in the middle. Tap the water and Bubbles swims over to your
/// finger and blows you bubbles.
/// Prototype: 2-Daily-10a-main.html, 2-Daily-10b-main-played.html, 1-Onboarding-03-first-home.html
struct HomeView: View {
    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tapBubbles: [TapBubble] = []
    @State private var tapsInARow = 0
    @State private var lastTap = Date.distantPast
    @State private var giggleUntil = Date.distantPast
    @State private var toast: (text: String, until: Date)?
    @State private var uiHidden = false
    @State private var comingSoon: ComingSoon?
    @State private var showAquaArt = false
    @State private var show3D = false
    /// Where Bubbles is swimming (in the prototype's 1194 × 834 space).
    @State private var swim = SwimPath.resting
    @State private var facingLeft = false
    /// When Bubbles came back from Aqua Art: happy flip and hearts.
    @State private var celebrateStart = Date.distantPast

    private var fishName: String { game.bubbles?.name ?? "Bubbles" }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let now = timeline.date
                let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
                ZStack {
                    TankBackdrop(style: .decorated, time: t)
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { location in
                            tapWater(at: location, size: geo.size, now: .now)
                        }
                        .accessibilityElement()
                        .accessibilityLabel("Aquarium water")
                        .accessibilityHint("Tap and \(fishName) swims to you")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { tapWater(at: geo.size.fromDesign(450, 300), size: geo.size, now: .now) }

                    fishLayer(size: geo.size, t: t, now: now)
                        .allowsHitTesting(false)

                    heartsLayer(size: geo.size, now: now)
                        .allowsHitTesting(false)

                    TapBubblesLayer(bubbles: tapBubbles, now: now)
                        .allowsHitTesting(false)

                    if !uiHidden {
                        speech(now: now)
                            .position(geo.size.fromDesign(800, 230))
                            .allowsHitTesting(false)
                        chrome(size: geo.size, now: now)
                            .transition(.opacity)
                    } else {
                        showUIButton
                    }
                }
            }
        }
        .ignoresSafeArea()
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: tapBubbles.count)
        .sensoryFeedback(.success, trigger: giggleUntil)
        .sheet(item: $comingSoon) { ComingSoonCard(item: $0) }        .fullScreenCover(isPresented: $show3D) {
            if let fish = game.bubbles { Fish3DViewer(fish: fish) }
        }
        .fullScreenCover(isPresented: $showAquaArt) {
            if let fish = game.bubbles {
                AquaArtView(fishID: fish.id) { earned in
                    // The camera has just dived into the water: switch to the
                    // home tank with no slide, then Bubbles shows off.
                    var instant = Transaction()
                    instant.disablesAnimations = true
                    withTransaction(instant) { showAquaArt = false }
                    swim = .resting
                    facingLeft = false
                    celebrateStart = .now
                    giggleUntil = .now.addingTimeInterval(3.5)
                    if earned > 0 {
                        toast = ("\(fishName) has colours again! +\(earned) Moti", .now.addingTimeInterval(4))
                    }
                }
            }
        }
    }

    // MARK: Fish

    /// Seconds since Bubbles came back from Aqua Art (nil if not celebrating).
    private func celebration(at now: Date) -> Double? {
        let p = now.timeIntervalSince(celebrateStart)
        return p >= 0 && p < 4 ? p : nil
    }

    @ViewBuilder
    private func fishLayer(size: CGSize, t: Double, now: Date) -> some View {
        let s = size.designScale
        let fish = game.bubbles
        let blank = fish?.isBlank ?? true
        let mood: BubblesFishView.Mood = now < giggleUntil ? .giggle : (game.foodLevel(now: now) < 0.3 && !blank ? .sad : .normal)
        let anchor = swim.point(at: now)
        // Happy: a little hop while the 3D fish spins all the way round.
        let flip = celebration(at: now).map { min(1, $0 / 1.1) } ?? 1
        let hop = -sin(flip * .pi) * 70
        // A happy wiggle when he giggles at your bubbles.
        let wiggle = now < giggleUntil ? sin(t * 18) * 6 : 0

        // Pip (blue) and a pink friend swim behind Bubbles.
        SimpleFishView(bodyColor: Theme.sky, finColor: Theme.skyDark, scale: s, time: t)
            .position(size.fromDesign(330 - sin(t * 2 * .pi / 7) * 30, 270 + sin(t * 2 * .pi / 3 + 0.8) * 6))
        SimpleFishView(bodyColor: Theme.pink, finColor: Theme.hotPink, scale: 0.8 * s, facingLeft: true, time: t + 2)
            .position(size.fromDesign(900 + sin(t * 2 * .pi / 9 + 1.6) * 30, 505 + sin(t * 2 * .pi / 3 + 1.6) * 6))

        // Bubbles in 3D, wearing the child's painting and playing the Blender
        // swim animation. Turning and spinning happen in 3D.
        // Only render the tank's 3D fish while you can actually see it.
        if let fish, !showAquaArt, !show3D {
            Fish3DView(fish: fish, scale: s, facingLeft: facingLeft, sad: mood == .sad, spin: celebrateStart)
                .rotationEffect(.degrees(wiggle))
                .position(size.fromDesign(anchor.x + sin(t * 2 * .pi / 9) * 20, anchor.y + sin(t * 2 * .pi / 3) * 6 + hop))
        }
    }

    /// Hearts float up from Bubbles after the jump-in.
    @ViewBuilder
    private func heartsLayer(size: CGSize, now: Date) -> some View {
        if let p = celebration(at: now), p > 0.6 {
            let s = size.designScale
            let anchor = swim.point(at: now)
            let rise = (p - 0.6) * 30
            let fade = p > 3 ? 1 - (p - 3) : 1
            ForEach(Array([(-60.0, -120.0, 1.3), (0, -160, 1.0), (60, -125, 1.15)].enumerated()), id: \.offset) { i, heart in
                Image(systemName: "heart.fill")
                    .font(.system(size: 34 * heart.2 * s, weight: .black))
                    .foregroundStyle(Theme.blush)
                    .overlay(Image(systemName: "heart").font(.system(size: 34 * heart.2 * s, weight: .black)).foregroundStyle(Theme.ink))
                    .scaleEffect(1 + 0.08 * sin(p * 6 + Double(i)))
                    .position(size.fromDesign(anchor.x + heart.0, anchor.y + heart.1 - rise - Double(i) * 6))
                    .opacity(fade)
            }
        }
    }

    private func speech(now: Date) -> some View {
        SpeechBubble(text: speechText(now: now))
            .fixedSize()
            .animation(.spring(duration: 0.3), value: speechText(now: now))
    }

    private func speechText(now: Date) -> String {
        if celebration(at: now) != nil { return "I love my new colours, \(game.childName)!" }
        if now < giggleUntil { return "Hee hee, bubbles!" }
        if game.bubbles?.isBlank ?? true { return "The rain washed my colours away!" }
        let hour = Calendar.current.component(.hour, from: now)
        let greeting = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
        return "\(greeting), \(game.childName)!"
    }

    // MARK: Buttons, pills and bars

    private func chrome(size: CGSize, now: Date) -> some View {
        ZStack {
            // Top-left: who and which day. Top-right: counters.
            VStack(alignment: .leading, spacing: 18) {
                profilePill(now: now)
                HStack(spacing: 14) {
                    roundIconButton("eye.fill", label: "Just watch the tank") {
                        withAnimation { uiHidden = true }
                    }
                    roundIconButton("cube.fill", label: "See \(fishName) in 3D") {
                        show3D = true
                    }
                }
                .padding(.leading, 30)
                leftRail(now: now)
                    .padding(.leading, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, 20)
            .padding(.top, 18)

            VStack(alignment: .trailing, spacing: 22) {
                statusPills
                rightRail
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(.trailing, 20)
            .padding(.top, 18)

            if let hint = hintText(now: now) {
                HintChip(text: hint)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 92)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }

            GoodDaysBar(goodDays: game.data.goodDays)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 24)
        }
    }

    private func profilePill(now: Date) -> some View {
        HStack(spacing: 10) {
            Text(String(game.childName.prefix(1)))
                .font(Theme.font(24))
                .frame(width: 46, height: 46)
                .background(Circle().fill(Theme.tangerine))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
            VStack(alignment: .leading, spacing: 0) {
                Text(game.childName).font(Theme.font(22))
                Text("Day \(game.dayNumber(now: now)) with \(fishName)").font(Theme.font(15, .bold))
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

    private var statusPills: some View {
        HStack(spacing: 12) {
            StatusPill(value: game.data.moti, label: "Moti") { MotiIcon() }
            StatusPill(value: game.data.taare, label: "Taare") { TaaraIcon() }
            StatusPill(value: game.data.streak, label: "day streak") {
                Image(systemName: "flame.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.coral)
            }
            StatusPill(value: game.data.shields, label: "streak shields") {
                Image(systemName: "shield.lefthalf.filled").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.skyDark)
            }
        }
        .animation(.spring(duration: 0.4), value: game.data.moti)
    }

    private func leftRail(now: Date) -> some View {
        VStack(spacing: 14) {
            RingButton(title: "Food", systemImage: "takeoutbag.and.cup.and.straw.fill", fill: Theme.sunshine,
                       level: game.foodLevel(now: now)) { comingSoon = .food }
            RingButton(title: "Aqua Care", systemImage: "bubbles.and.sparkles.fill", fill: Theme.mint,
                       level: game.cleanLevel(now: now)) { comingSoon = .aquaCare }
            RingButton(title: "Inventory", systemImage: "shippingbox.fill", fill: Color(hex: 0xC9C0F7)) { comingSoon = .inventory }
        }
    }

    private var rightRail: some View {
        let blank = game.bubbles?.isBlank ?? true
        let playLeft = game.playTapsToday() < GameRules.playTapsNeeded
        return VStack(spacing: 14) {
            RingButton(title: "Missions", systemImage: "checklist", fill: Theme.cream,
                       badge: playLeft ? "1" : nil) { comingSoon = .missions }
            RingButton(title: "Aqua Art", systemImage: "paintbrush.pointed.fill", fill: Theme.pink,
                       badge: blank ? "!" : nil) { showAquaArt = true }
            RingButton(title: "Shop", systemImage: "bag.fill", fill: Theme.lemon) { comingSoon = .shop }
            RingButton(title: "Scrapbook", systemImage: "book.closed.fill", fill: Theme.paleWater) { comingSoon = .scrapbook }
        }
    }

    private func roundIconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 60, height: 60)
                .background(Circle().fill(Theme.cream))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                .background(Circle().fill(Theme.ink).offset(y: 5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var showUIButton: some View {
        roundIconButton("eye.slash.fill", label: "Show buttons again") {
            withAnimation { uiHidden = false }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.leading, 50)
        .padding(.top, 30)
    }

    private func hintText(now: Date) -> String? {
        if let toast, now < toast.until { return toast.text }
        if game.bubbles?.isBlank ?? true { return "Tap Aqua Art to paint \(fishName)!" }
        if game.playTapsToday(now: now) < GameRules.playTapsNeeded { return "Tap the water and \(fishName) swims to you" }
        return nil
    }

    // MARK: Tapping the water

    private func tapWater(at point: CGPoint, size: CGSize, now: Date) {
        // Bubbles swims over so his mouth meets your finger…
        let finger = CGPoint(x: point.x / size.width * Theme.designSize.width,
                             y: point.y / size.height * Theme.designSize.height)
        let current = swim.point(at: now)
        if abs(finger.x - current.x) > 40 {
            withAnimation(.easeInOut(duration: 0.25)) { facingLeft = finger.x < current.x }
        }
        let target = SwimPath.target(forFinger: finger, facingLeft: facingLeft)
        swim = SwimPath(from: current, to: target, start: now)

        // …then blows you three little bubbles when he gets there.
        let arrive = now.addingTimeInterval(swim.duration * 0.85)
        tapBubbles.removeAll { now.timeIntervalSince($0.born) > TapBubble.lifetime }
        let mouth = size.fromDesign(target.x + (facingLeft ? -1 : 1) * SwimPath.mouth.x, target.y + SwimPath.mouth.y)
        tapBubbles += [
            TapBubble(origin: mouth, born: arrive, radius: 9, drift: -5),
            TapBubble(origin: mouth, born: arrive.addingTimeInterval(0.18), radius: 7, drift: 6),
            TapBubble(origin: mouth, born: arrive.addingTimeInterval(0.36), radius: 5, drift: -3),
        ]

        // After a while with no taps, he drifts back to the middle.
        Task {
            try? await Task.sleep(for: .seconds(6))
            guard Date.now.timeIntervalSince(lastTap) >= 5.9 else { return }
            let from = swim.point(at: .now)
            withAnimation(.easeInOut(duration: 0.25)) { facingLeft = SwimPath.home.x < from.x }
            swim = SwimPath(from: from, to: SwimPath.home, start: .now)
        }

        tapsInARow = now.timeIntervalSince(lastTap) < 3 ? tapsInARow + 1 : 1
        lastTap = now
        if tapsInARow == GameRules.giggleAfterTaps {
            giggleUntil = now.addingTimeInterval(2.5)
        }

        let earned = game.registerWaterTap(now: now)
        if earned > 0 {
            toast = ("Play mission done! +\(earned) Moti", now.addingTimeInterval(3))
        }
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
    /// His mouth, measured from the centre of his drawing (facing right).
    static let mouth = CGPoint(x: 98, y: 35)
    /// He stays in open water, clear of the rails and the sand.
    static let swimArea = CGRect(x: 280, y: 200, width: 640, height: 400)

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

// MARK: - Tap bubbles

struct TapBubble: Identifiable {
    static let lifetime: TimeInterval = 2
    let id = UUID()
    let origin: CGPoint
    let born: Date
    let radius: CGFloat
    let drift: CGFloat
}

private struct TapBubblesLayer: View {
    let bubbles: [TapBubble]
    let now: Date

    var body: some View {
        Canvas { context, _ in
            for b in bubbles {
                let age = now.timeIntervalSince(b.born)
                guard age >= 0, age < TapBubble.lifetime else { continue }
                let p = age / TapBubble.lifetime
                let r = b.radius * (0.4 + 0.7 * min(1, p * 3))
                let center = CGPoint(x: b.origin.x + b.drift * sin(p * .pi * 2), y: b.origin.y - 260 * p)
                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                let opacity = p < 0.15 ? p / 0.15 : 1 - (p - 0.15) / 0.85
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.28 * opacity)))
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)), lineWidth: 3)
                let shine = CGRect(x: center.x - r * 0.45, y: center.y - r * 0.55, width: r * 0.35, height: r * 0.35)
                context.fill(Path(ellipseIn: shine), with: .color(.white.opacity(opacity)))
            }
        }
    }
}

// MARK: - Good Days bar

private struct GoodDaysBar: View {
    let goodDays: Int

    var body: some View {
        let chapter = GameRules.chapter(goodDays: goodDays)
        let target = GameRules.nextChapterTarget(goodDays: goodDays)
        HStack(spacing: 14) {
            Text("Good Days")
                .font(Theme.font(16, .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 2)
                .background(Capsule().fill(Theme.ink))
            if let target {
                ProgressView(value: Double(goodDays), total: Double(target))
                    .tint(Theme.leaf)
                    .frame(width: 160)
                Text("\(goodDays) of \(target) to Chapter \(chapter + 1)")
                    .font(Theme.font(18))
            } else {
                Text("Every chapter unlocked!").font(Theme.font(18))
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Placeholder for screens we build next

enum ComingSoon: String, Identifiable {
    case food, aquaCare, inventory, missions, aquaArt, shop, scrapbook
    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: "Food"
        case .aquaCare: "Aqua Care"
        case .inventory: "Inventory"
        case .missions: "Today's missions"
        case .aquaArt: "Aqua Art"
        case .shop: "Shop"
        case .scrapbook: "Scrapbook"
        }
    }
}

private struct ComingSoonCard: View {
    let item: ComingSoon
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Text(item.title).font(Theme.font(36))
            Text("This screen is coming in the next build step.")
                .font(Theme.font(20, .bold))
                .multilineTextAlignment(.center)
            Button("Back to the tank") { dismiss() }
                .buttonStyle(.chunky)
        }
        .foregroundStyle(Theme.ink)
        .padding(40)
        .presentationDetents([.medium])
    }
}

#Preview(traits: .landscapeLeft) {
    let state = GameState(store: .inMemory())
    state.setName("Aarav")
    return HomeView().environment(state)
}

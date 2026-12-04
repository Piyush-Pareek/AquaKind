
import SwiftUI

// The fish who watch the child make their plant: who they are, what colours
// they love, the wishes they make, and the round tank window they watch from.

// MARK: - Who's in the tank

enum TankFriend: CaseIterable {
    case bubbles, pip, mishti

    /// Bubbles uses the child's name for him; the friends have their own.
    var name: String {
        switch self {
        case .bubbles: "Bubbles"
        case .pip: "Pip"
        case .mishti: "Mishti"
        }
    }

    /// Bubbles loves the colours the child painted him; the others have favourites.
    func loves(bubblesPaint: FishPaint) -> [UInt32] {
        switch self {
        case .bubbles:
            let own = Array(Set(bubblesPaint.colors.values))
            return own.isEmpty ? [0xFF8A4C, 0xFFC93C, 0xFFE27A] : own
        case .pip:
            return [0x4FC3D9, 0x5B8DEF, 0x7FE0C4]      // aqua, blue, mint
        case .mishti:
            return [0xFF5C8A, 0x8E7CF0, 0xFF9E80]      // pink, purple, peach
        }
    }

    var reason: String {
        switch self {
        case .bubbles: "like my own colours"
        case .pip: "like the river"
        case .mishti: "like gulab jamun"
        }
    }

    /// Checked in this order, so Pip and Mishti speak up before Bubbles.
    static let lovePriority: [TankFriend] = [.pip, .mishti, .bubbles]

    func loveLine(color: UInt32, name: String) -> StoryLine {
        let colour = Palette.swatch(for: color)?.name ?? "That colour"
        return StoryLine(text: "\(name): \(colour)! I love \(colour.lowercased()), \(reason)!", feeling: .love)
    }

    /// So the three fish don't bob in step.
    var phase: Double {
        switch self {
        case .bubbles: 0
        case .pip: 1.1
        case .mishti: 2.3
        }
    }
}

// MARK: - Wishes

/// "Pip wishes for blue tips": colour that part in that colour to make it come true.
struct Wish: Equatable {
    let friend: TankFriend
    let part: PlantPart
    let color: UInt32

    /// A new wish, from a different fish than last time.
    /// `among`: only the fish that are really in the child's tank.
    static func make(after previous: TankFriend?, bubblesPaint: FishPaint, among: [TankFriend] = TankFriend.allCases) -> Wish {
        let choices = among.filter { $0 != previous }
        let friend = (choices.isEmpty ? among : choices).randomElement() ?? .bubbles
        let color = friend.loves(bubblesPaint: bubblesPaint).randomElement() ?? 0x5B8DEF
        let part = PlantPart.allCases.randomElement() ?? .tips
        return Wish(friend: friend, part: part, color: color)
    }
}

/// Something the fish in the window do: all cheer, one flips with love,
/// or Bubbles squishes his face on the glass.
struct FriendMoment: Equatable {
    enum Kind { case cheer, love, squish }
    var friend: TankFriend?
    var kind: Kind
    var start = Date.now
}

// MARK: - "Ask the fish" colour bubbles

struct AskBubble: Identifiable {
    let id = UUID()
    let friend: TankFriend
    let color: UInt32
}

struct AskBubbleView: View {
    let bubble: AskBubble
    let name: String
    var onPop: () -> Void

    var body: some View {
        Button(action: onPop) {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(Color(hex: bubble.color))
                    Ellipse()
                        .fill(.white.opacity(0.6))
                        .frame(width: 26, height: 12)
                        .rotationEffect(.degrees(-35))
                        .offset(x: -18, y: -22)
                    Circle().strokeBorder(.white, lineWidth: 4)
                    Circle().strokeBorder(Theme.ink, lineWidth: 2)
                }
                .frame(width: 84, height: 84)
                Text(name)
                    .font(Theme.font(14, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .background(Capsule().fill(Theme.cream))
            }
        }
        .buttonStyle(.plain)
        // Bubbles drift gently up and down.
        .phaseAnimator([false, true]) { view, up in
            view.offset(y: up ? -8 : 8)
        } animation: { _ in .easeInOut(duration: 1.4) }
        .accessibilityLabel("\(name)'s colour bubble: \(Palette.swatch(for: bubble.color)?.name ?? "colour")")
        .accessibilityHint("Pop it to paint with this colour")
    }
}

// MARK: - The tank window

/// A round window into the tank: Bubbles, Pip and Mishti watch the child
/// make their plant, and react. Tap it to make it bigger or smaller.
struct TankWindow: View {
    let fish: Fish
    /// The child's other real fish (up to two): they take the places of the
    /// .pip and .mishti friends. Missing ones simply aren't shown.
    var others: [Fish] = []
    /// The real tank: the child's sand, plants and decorations.
    var plants: [Plant] = []
    var decor: [Decor] = []
    var sand: Color = Theme.sand
    var size: CGFloat
    var isBig: Bool
    /// Where Bubbles looks, in his SVG coordinates.
    var lookAt: CGPoint?
    var moment: FriendMoment?
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let age = moment.map { timeline.date.timeIntervalSince($0.start) } ?? 99
                ZStack {
                    TankBackdrop(style: .plain, time: t, sand: sand)
                    PlantsLayer(plants: plants, size: CGSize(width: size, height: size), time: t)
                    DecorLayer(decor: decor, size: CGSize(width: size, height: size))
                    if others.count > 0 {
                        friendView(.pip, t: t, age: age)
                            .position(x: size * 0.28, y: size * 0.3)
                    }
                    if others.count > 1 {
                        friendView(.mishti, t: t, age: age)
                            .position(x: size * 0.74, y: size * 0.33)
                    }
                    friendView(.bubbles, t: t, age: age)
                        .position(x: size * 0.5, y: size * 0.62)
                    // Glass shine
                    Ellipse()
                        .fill(.white.opacity(0.5))
                        .frame(width: size * 0.28, height: size * 0.11)
                        .rotationEffect(.degrees(-35))
                        .offset(x: -size * 0.24, y: -size * 0.3)
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Theme.cream, lineWidth: Theme.outline))
            }
            .overlay(alignment: .bottom) {
                Text(isBig ? "Tap to make small" : "Tank window")
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.mint))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                    .offset(y: 10)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Tank window. Your fish are watching you make their plant.")
        .accessibilityHint(isBig ? "Tap to make it smaller" : "Tap to make it bigger")
    }

    // MARK: Each fish

    private struct FX {
        var hop: CGFloat = 0
        var spin: Double = 0
        var squishX: CGFloat = 1
        var squishY: CGFloat = 1
        var heart = false
        var heartRise: CGFloat = 0
        var happy = false
    }

    private func effect(for friend: TankFriend, age: Double) -> FX {
        guard let moment, age < 1.2 else { return FX() }
        let p = age / 1.2
        var fx = FX()
        switch moment.kind {
        case .cheer:
            fx.hop = -sin(.pi * min(1, p * 1.6)) * size * 0.1
            fx.heart = true
            fx.heartRise = p * size * 0.1
            fx.happy = true
        case .love where moment.friend == friend:
            let e = p * p * (3 - 2 * p)
            fx.spin = 360 * e
            fx.heart = true
            fx.heartRise = p * size * 0.12
            fx.happy = true
        case .squish where moment.friend == friend:
            let s = sin(.pi * p)
            fx.squishX = 1 + 0.25 * s
            fx.squishY = 1 - 0.2 * s
            fx.happy = true
        default:
            break
        }
        return fx
    }

    @ViewBuilder
    private func friendView(_ friend: TankFriend, t: Double, age: Double) -> some View {
        let fx = effect(for: friend, age: age)
        let bob = sin(t * 2 + friend.phase) * size * 0.015
        Group {
            switch friend {
            case .bubbles:
                BubblesFishView(paint: fish.paint, strokes: fish.strokes, outlineDone: fish.hasOutline,
                                ownOutline: fish.ownOutline ?? false,
                                mood: fx.happy ? .giggle : .normal, scale: size * 0.55 / 270, time: t,
                                lookAt: lookAt,
                                blink: t.truncatingRemainder(dividingBy: 4.2) < 0.18)
            case .pip:
                if let friend = others.first { FishPortrait(fish: friend, width: size * 0.3) }
            case .mishti:
                if others.count > 1 { FishPortrait(fish: others[1], width: size * 0.28).scaleEffect(x: -1, y: 1) }
            }
        }
        .scaleEffect(x: fx.squishX, y: fx.squishY)
        .rotationEffect(.degrees(fx.spin))
        .overlay(alignment: .top) {
            if fx.heart {
                Image(systemName: "heart.fill")
                    .font(.system(size: size * 0.09, weight: .black))
                    .foregroundStyle(Theme.blush)
                    .offset(y: -size * 0.06 - fx.heartRise)
            }
        }
        .offset(y: bob + fx.hop)
    }
}

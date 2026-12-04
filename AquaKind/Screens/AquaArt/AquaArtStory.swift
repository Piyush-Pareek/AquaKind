import SwiftUI

// Bubbles' story in Aqua Art: what he says, how he feels, and how each part
// of him reacts when the child colours it.

// MARK: - What Bubbles says

enum Feeling: Equatable {
    case worried, happy, excited, love, proud

    var emoji: String {
        switch self {
        case .worried: "🥺"
        case .happy: "😊"
        case .excited: "🤩"
        case .love: "🥰"
        case .proud: "😎"
        }
    }
}

struct StoryLine: Equatable {
    var text: String
    var feeling: Feeling
}

enum AquaArtStory {
    /// What Bubbles says right now, from where the child is in the story.
    static func line(tool: ArtTool, outlineDone: Bool, traced: Double, tracingReady: Bool,
                     paint: FishPaint, hasStrokes: Bool) -> StoryLine {
        if tool == .eraser {
            return StoryLine(text: "Oops? Rub out anything you don't like.", feeling: .happy)
        }
        if !outlineDone {
            if tracingReady {
                return StoryLine(text: "Wow, you drew all of me! Keep your lines, or make them neat?", feeling: .excited)
            }
            if traced > 0.02 {
                return StoryLine(text: "Ooh! I can feel my lines coming back! Keep going!", feeling: .happy)
            }
            if paint.isBlank && !hasStrokes {
                return tool == .fill
                    ? StoryLine(text: "Brrr… the rain washed me pale. Pick a colour and tap me?", feeling: .worried)
                    : StoryLine(text: "Brrr… the rain washed me pale. Can you trace my dotted lines?", feeling: .worried)
            }
            return StoryLine(text: "Ooh, colours! Want to trace my lines too?", feeling: .happy)
        }
        let left = FishPaint.Part.allCases.count - paint.paintedCount
        if left == 0 {
            return StoryLine(text: "I feel like ME again! What will you name me?", feeling: .proud)
        }
        if paint.isBlank && !hasStrokes {
            return StoryLine(text: "Ta-da! I have my shape back! Now my colours…", feeling: .excited)
        }
        if tool != .fill {
            return StoryLine(text: "Colour me in! Every stroke tickles!", feeling: .happy)
        }
        return StoryLine(text: "\(left) more part\(left == 1 ? "" : "s") and I'm all better!", feeling: .happy)
    }

    /// The first time a part gets colour, Bubbles remembers something.
    static func memory(for part: FishPaint.Part) -> StoryLine {
        switch part {
        case .tail: StoryLine(text: "My tail! I remember zooming down the river!", feeling: .excited)
        case .body: StoryLine(text: "My body feels warm and cosy again!", feeling: .love)
        case .fins: StoryLine(text: "Flap flap! My fins are back!", feeling: .excited)
        case .sideFin: StoryLine(text: "Hee hee, that tickles my little fin!", feeling: .happy)
        case .stripe: StoryLine(text: "Stripes! My Mumma has stripes just like these!", feeling: .love)
        }
    }

    static func named(_ name: String) -> StoryLine {
        StoryLine(text: "\(name)! I LOVE my new name!", feeling: .love)
    }

    static let undo = StoryLine(text: "No problem, let's try that again!", feeling: .happy)
}

// MARK: - Speech bubble that types itself out

struct TalkingBubble: View {
    let line: StoryLine
    @State private var visible = 0
    @State private var popped = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SpeechBubble(text: line.text, fontSize: 20, visibleCount: visible)
            .overlay(alignment: .topLeading) {
                Text(line.feeling.emoji)
                    .font(.system(size: 30))
                    .offset(x: -12, y: -18)
            }
            .scaleEffect(popped ? 1 : 0.85, anchor: .bottomLeading)
            .task(id: line) {
                if reduceMotion {
                    visible = line.text.count
                    popped = true
                    return
                }
                visible = 0
                popped = false
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { popped = true }
                for i in 1...max(1, line.text.count) {
                    try? await Task.sleep(for: .milliseconds(28))
                    if Task.isCancelled { return }
                    visible = i
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Bubbles says: \(line.text)")
    }
}

// MARK: - How Bubbles reacts to being coloured

struct Reaction: Equatable {
    enum Kind { case wiggle, bounce, hop, shimmy }
    let kind: Kind
    /// New every time, so the same reaction can play twice in a row.
    let id = UUID()
}

/// How far each reaction moves the fish.
struct ReactionAmounts {
    var angle: Double = 0
    var squash: CGFloat = 0
    var hop: CGFloat = 0
    var shimmy: CGFloat = 0

    static let none = ReactionAmounts()
}

extension Reaction.Kind {
    var amounts: ReactionAmounts {
        switch self {
        case .wiggle: ReactionAmounts(angle: 7)
        case .bounce: ReactionAmounts(squash: 0.06)
        case .hop: ReactionAmounts(hop: 16)
        case .shimmy: ReactionAmounts(shimmy: 7)
        }
    }
}

extension FishPaint.Part {
    /// Tail wiggles, body squishes, fins hop, stripes shimmy.
    var reaction: Reaction.Kind {
        switch self {
        case .tail: .wiggle
        case .body: .bounce
        case .fins, .sideFin: .hop
        case .stripe: .shimmy
        }
    }
}

/// The values the reaction animation moves.
struct ReactionPose {
    var angle: Double = 0
    var squash: CGFloat = 0
    var hop: CGFloat = 0
    var shimmy: CGFloat = 0
}

// MARK: - Plants

extension AquaArtStory {

}

/// Wiggle, squish, hop or shimmy when something gets colour.
struct ReactionAnimation: ViewModifier {
    let reaction: Reaction?

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: ReactionPose(), trigger: reaction) { view, pose in
            view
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
    }
}

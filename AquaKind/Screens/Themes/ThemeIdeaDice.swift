import SwiftUI

/// 💡 on the drawing page (themes with creative guidance, docs/Theme_Christmas.md §8):
/// the page opens blank, and an idea comes only when the child asks for one.
/// After about 20 s with nothing drawn, it wiggles once, with no voice and no pop-up.
struct ThemeIdeaButton: View {
    /// Bump to wiggle it once.
    var wiggles: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(.white)
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.sunshine)
                    .shadow(color: Theme.sunshine.opacity(0.6), radius: 4)
            }
            .frame(width: 54, height: 54)
            .shadow(color: .black.opacity(0.18), radius: 5, y: 3)
        }
        .buttonStyle(SquishStyle())
        .keyframeAnimator(initialValue: 0.0, trigger: wiggles) { content, angle in
            content.rotationEffect(.degrees(angle))
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(16, duration: 0.1)
                LinearKeyframe(-16, duration: 0.16)
                LinearKeyframe(10, duration: 0.14)
                LinearKeyframe(-6, duration: 0.12)
                LinearKeyframe(0, duration: 0.1)
            }
        }
        .accessibilityLabel("Get an idea")
    }
}

/// The idea: **two picture dice**, like story dice. One shows a real thing
/// from the theme (never a finished drawing), one shows a twist (😴 sleepy,
/// 🐘 giant…). Then "A bell fish that's sleepy!" and one question.
/// 🎲 Again rolls them; ✓ OK closes it. Nothing ever checks whether the
/// drawing matches: it's only a spark. When the child is making a thing they
/// chose (Discover & Build), that die stays put and only the twist rolls.
struct ThemeIdeaCard: View {
    let idea: ThemeIdea
    let category: ArtCategory
    var onSpeak: () -> Void
    var onAgain: () -> Void
    var onOK: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rolls = 0

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 26) {
                PictureDie(face: idea.thing.picture, tint: Color(hex: 0xEAF6FF), rolls: idea.kept ? 0 : rolls,
                           delay: 0, still: reduceMotion)
                Text("+")
                    .font(Theme.font(40, .heavy))
                    .foregroundStyle(Theme.ink.opacity(0.35))
                PictureDie(face: idea.twist.emoji, tint: Theme.lemon.opacity(0.6), rolls: rolls,
                           delay: 0.12, still: reduceMotion)
            }
            .padding(.top, 6)
            .accessibilityHidden(true)

            Text(Self.capitalised(idea.text(for: category)))
                .font(Theme.font(34, .heavy))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
            Text(idea.twist.question)
                .font(Theme.font(22, .bold))
                .foregroundStyle(Theme.ink.opacity(0.65))
                .multilineTextAlignment(.center)

            HStack(spacing: 18) {
                GlossyCircleButton(symbol: "speaker.wave.2.fill", tint: Color(hex: 0x5B8DEF), size: 56,
                                   label: "Read the idea aloud", action: onSpeak)
                GlossyPillButton(title: "Again", symbol: "dice.fill", tint: Theme.sunshine, height: 60) {
                    rolls += 1
                    onAgain()
                }
                GlossyPillButton(title: "OK", symbol: "checkmark", height: 60, action: onOK)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 30)
        .frame(width: 580)
        .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(Color(hex: 0xFBFAF6)))
        .overlay(RoundedRectangle(cornerRadius: 40, style: .continuous).strokeBorder(Theme.sunshine, lineWidth: 6))
        .shadow(color: .black.opacity(0.25), radius: 20, y: 10)
        .onAppear { rolls += 1 }
    }

    static func capitalised(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// One picture die: a soft rounded cube with a picture on it. Each roll it
/// jumps, tumbles twice round and lands.
private struct PictureDie: View {
    let face: String
    let tint: Color
    let rolls: Int
    let delay: Double
    let still: Bool

    private struct Motion {
        var spin = 0.0
        var lift = 0.0
    }

    var body: some View {
        die
            .keyframeAnimator(initialValue: Motion(), trigger: still ? 0 : rolls) { content, m in
                content
                    .rotation3DEffect(.degrees(m.spin), axis: (x: 1, y: 1, z: 0.2), perspective: 0.5)
                    .offset(y: -m.lift)
            } keyframes: { _ in
                KeyframeTrack(\.spin) {
                    LinearKeyframe(0, duration: delay)
                    CubicKeyframe(720, duration: 0.6)
                }
                KeyframeTrack(\.lift) {
                    LinearKeyframe(0, duration: delay)
                    SpringKeyframe(46, duration: 0.25)
                    SpringKeyframe(0, duration: 0.35, spring: .bouncy)
                }
            }
    }

    private var die: some View {
        Text(face)
            .font(.system(size: 80))
            .frame(width: 140, height: 140)
            .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(tint))
            .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white).offset(y: 6))
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white, lineWidth: 5))
            .shadow(color: .black.opacity(0.18), radius: 6, y: 5)
    }
}

/// The idea, small at the top of the page after ✓ OK, to glance back at.
/// Tap it to open the card again.
struct ThemeIdeaPill: View {
    let text: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill").foregroundStyle(Theme.sunshine)
                Text(text)
                    .font(Theme.font(18, .heavy))
                    .foregroundStyle(Theme.ink.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 18)
            .frame(height: 44)
            .background(Capsule().fill(.white))
            .overlay(Capsule().strokeBorder(Theme.sunshine.opacity(0.7), lineWidth: 2.5))
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        }
        .buttonStyle(SquishStyle())
        .accessibilityLabel("Your idea: \(text). Tap to see it again.")
    }
}

// MARK: - 🌀 Squiggle start

/// 🌀 on the drawing page (docs/Theme_Ideas_Playbook.md §2, from Winnicott's
/// Squiggle Game): one random wobbly line appears on the paper, in the
/// theme's colours, and the child turns it into anything. Every child gets a
/// different squiggle, so every result is different.
struct SquiggleButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(.white)
                Image(systemName: "scribble.variable")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color(hex: 0xC9372C))
            }
            .frame(width: 54, height: 54)
            .shadow(color: .black.opacity(0.18), radius: 5, y: 3)
        }
        .buttonStyle(SquishStyle())
        .accessibilityLabel("Start from a squiggle")
    }
}

enum Squiggle {
    /// A smooth, random line of 2–4 curves, near the middle of the page.
    static func random(in page: CGSize) -> Path {
        let box = CGRect(x: page.width * 0.28, y: page.height * 0.26, width: page.width * 0.44, height: page.height * 0.48)
        func point() -> CGPoint {
            CGPoint(x: box.minX + CGFloat.random(in: 0...1) * box.width,
                    y: box.minY + CGFloat.random(in: 0...1) * box.height)
        }
        var p = Path()
        var current = point()
        p.move(to: current)
        // Each curve leaves the way the last one arrived, so the line flows smoothly.
        var lastControl = CGPoint(x: current.x - 60, y: current.y)
        for _ in 0..<Int.random(in: 2...4) {
            let to = point()
            let c1 = CGPoint(x: 2 * current.x - lastControl.x, y: 2 * current.y - lastControl.y)
            let c2 = point()
            p.addCurve(to: to, control1: clamp(c1, to: box.insetBy(dx: -80, dy: -80)), control2: c2)
            lastControl = c2
            current = to
        }
        return p
    }

    private static func clamp(_ p: CGPoint, to r: CGRect) -> CGPoint {
        CGPoint(x: min(max(p.x, r.minX), r.maxX), y: min(max(p.y, r.minY), r.maxY))
    }
}

import SwiftUI

/// The sea guide, drawn in the logo's style: flat colours, thick navy
/// outline, rosy cheeks. They bob gently, blink, and their mouth moves
/// while they talk. All four face right (towards the speech bubble).
struct GuideCharacterView: View {
    var kind: GuideKind
    /// Seconds; drives bobbing, blinking and talking.
    var time: Double
    var talking = false
    var size: CGFloat = 220

    var body: some View {
        Canvas { context, canvasSize in
            context.scaleBy(x: canvasSize.width / 220, y: canvasSize.height / 220)
            context.translateBy(x: 0, y: CGFloat(sin(time * 1.6)) * 4)
            var pen = GuidePen(context: context, time: time, talking: talking)
            switch kind {
            case .turtle: pen.turtle()
            case .seahorse: pen.seahorse()
            case .octopus: pen.octopus()
            case .jellyfish: pen.jellyfish()
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(kind.name)
    }
}

/// Drawing helpers for the guides (220 × 220 box, facing right).
private struct GuidePen {
    var context: GraphicsContext
    let time: Double
    let talking: Bool

    // Not private, so the memberwise init stays usable from GuideCharacterView.
    var ink: Color { Theme.ink }
    var line: CGFloat { 4 }

    // MARK: Basics

    private func fillStroke(_ path: Path, _ color: Color, width: CGFloat? = nil) {
        context.fill(path, with: .color(color))
        context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: width ?? line, lineCap: .round, lineJoin: .round))
    }

    /// A thick coloured tube with an outline (tentacles, tails).
    private func tube(_ path: Path, _ color: Color, width: CGFloat) {
        context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: width + line * 2, lineCap: .round, lineJoin: .round))
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat, angle: CGFloat = 0) -> Path {
        let p = Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        return p.applying(CGAffineTransform(rotationAngle: angle).concatenating(CGAffineTransform(translationX: cx, y: cy)))
    }

    private var blinking: Bool { time.truncatingRemainder(dividingBy: 3.7) < 0.13 }

    private func eye(_ x: CGFloat, _ y: CGFloat, r: CGFloat) {
        if blinking {
            var lid = Path()
            lid.move(to: CGPoint(x: x - r, y: y))
            lid.addQuadCurve(to: CGPoint(x: x + r, y: y), control: CGPoint(x: x, y: y + r * 0.6))
            context.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: line, lineCap: .round))
            return
        }
        fillStroke(ellipse(x, y, r * 2, r * 2.15), .white, width: 3)
        context.fill(ellipse(x + r * 0.22, y + r * 0.12, r * 1.1, r * 1.2), with: .color(ink))
        context.fill(ellipse(x + r * 0.45, y - r * 0.2, r * 0.42, r * 0.42), with: .color(.white))
    }

    private func cheek(_ x: CGFloat, _ y: CGFloat, r: CGFloat = 7) {
        context.fill(ellipse(x, y, r * 2, r * 1.5), with: .color(Color(hex: 0xFF7A8A).opacity(0.55)))
    }

    private func mouth(_ x: CGFloat, _ y: CGFloat, w: CGFloat) {
        if talking {
            let open = 3 + 6 * abs(sin(time * 13))
            fillStroke(ellipse(x, y + open / 2, w * 0.8, open + 3), Color(hex: 0xC9372C), width: 3)
        } else {
            var smile = Path()
            smile.move(to: CGPoint(x: x - w / 2, y: y))
            smile.addQuadCurve(to: CGPoint(x: x + w / 2, y: y), control: CGPoint(x: x, y: y + w * 0.55))
            context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: line, lineCap: .round))
        }
    }

    // MARK: Grandma Turtle

    mutating func turtle() {
        let paddle = CGFloat(sin(time * 2.2)) * 0.25
        // Back flipper and tail.
        fillStroke(ellipse(48, 160, 46, 22, angle: 0.5 - paddle), Color(hex: 0x9EE29A))
        // Neck and head.
        var neck = Path()
        neck.addRoundedRect(in: CGRect(x: 140, y: 112, width: 40, height: 30), cornerSize: CGSize(width: 12, height: 12))
        fillStroke(neck, Color(hex: 0x9EE29A))
        fillStroke(ellipse(178, 110, 70, 64), Color(hex: 0x9EE29A))
        // Shell: a dome with a darker rim and lighter plates.
        var shell = Path()
        shell.move(to: CGPoint(x: 26, y: 152))
        shell.addCurve(to: CGPoint(x: 160, y: 152), control1: CGPoint(x: 30, y: 52), control2: CGPoint(x: 156, y: 52))
        shell.closeSubpath()
        fillStroke(shell, Color(hex: 0x5CC46B))
        for (x, y, w) in [(93.0, 102.0, 40.0), (60.0, 124.0, 30.0), (126.0, 124.0, 30.0)] {
            fillStroke(ellipse(x, y, w, w * 0.8), Color(hex: 0x8FE09A), width: 3)
        }
        var rim = Path()
        rim.addRoundedRect(in: CGRect(x: 20, y: 146, width: 146, height: 16), cornerSize: CGSize(width: 8, height: 8))
        fillStroke(rim, Color(hex: 0x2E7D4A))
        // Front flipper, paddling.
        fillStroke(ellipse(150, 172, 48, 20, angle: -0.35 + paddle), Color(hex: 0x9EE29A))
        // Face: kind eyes behind round glasses, rosy cheek, smile.
        eye(186, 102, r: 8)
        context.stroke(ellipse(186, 102, 30, 30), with: .color(ink), lineWidth: 3)
        var bridge = Path()
        bridge.move(to: CGPoint(x: 201, y: 100))
        bridge.addLine(to: CGPoint(x: 210, y: 98))
        context.stroke(bridge, with: .color(ink), lineWidth: 3)
        cheek(170, 122)
        mouth(196, 128, w: 16)
        // A tiny flower on her head.
        for k in 0..<5 {
            let a = CGFloat(k) / 5 * 2 * .pi
            context.fill(ellipse(168 + cos(a) * 6, 76 + sin(a) * 6, 9, 9), with: .color(Theme.pink))
        }
        context.fill(ellipse(168, 76, 7, 7), with: .color(Theme.sunshine))
    }

    // MARK: Lehar the seahorse

    mutating func seahorse() {
        let body = Color(hex: 0xFF9E80)
        // Curly tail.
        var tail = Path()
        tail.move(to: CGPoint(x: 104, y: 150))
        tail.addCurve(to: CGPoint(x: 108, y: 200), control1: CGPoint(x: 92, y: 170), control2: CGPoint(x: 90, y: 196))
        tail.addArc(center: CGPoint(x: 122, y: 196), radius: 14, startAngle: .degrees(180), endAngle: .degrees(-40), clockwise: false)
        tube(tail, body, width: 18)
        // Back fin, fluttering.
        let flutter = 1 + 0.15 * CGFloat(sin(time * 14))
        var fin = Path()
        fin.move(to: CGPoint(x: 86, y: 100))
        fin.addQuadCurve(to: CGPoint(x: 84, y: 146), control: CGPoint(x: 86 - 34 * flutter, y: 122))
        fin.closeSubpath()
        fillStroke(fin, Theme.lemon)
        // Belly.
        fillStroke(ellipse(110, 122, 58, 82, angle: 0.15), body)
        for k in 0..<3 {
            var stripe = Path()
            let y = 106 + CGFloat(k) * 16
            stripe.move(to: CGPoint(x: 112, y: y))
            stripe.addQuadCurve(to: CGPoint(x: 134, y: y + 4), control: CGPoint(x: 124, y: y + 8))
            context.stroke(stripe, with: .color(Color(hex: 0xFFD1C2)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        // Crest spikes.
        for k in 0..<3 {
            var spike = Path()
            let x = 96 + CGFloat(k) * 14
            spike.move(to: CGPoint(x: x, y: 44))
            spike.addLine(to: CGPoint(x: x + 5, y: 26))
            spike.addLine(to: CGPoint(x: x + 11, y: 44))
            spike.closeSubpath()
            fillStroke(spike, Theme.lemon, width: 3)
        }
        // Head and snout.
        var snout = Path()
        snout.addRoundedRect(in: CGRect(x: 128, y: 56, width: 54, height: 22), cornerSize: CGSize(width: 11, height: 11))
        fillStroke(snout, body)
        fillStroke(ellipse(118, 62, 64, 56), body)
        eye(126, 58, r: 10)
        cheek(108, 78)
        mouth(176, 74, w: 10)
    }

    // MARK: Inku the octopus

    mutating func octopus() {
        let body = Theme.violet
        // Tentacles, waving.
        for k in 0..<5 {
            let baseX = 58 + CGFloat(k) * 26
            let phase = Double(k) * 0.9
            var arm = Path()
            arm.move(to: CGPoint(x: baseX, y: 140))
            arm.addCurve(to: CGPoint(x: baseX + CGFloat(sin(time * 2 + phase)) * 18, y: 205),
                         control1: CGPoint(x: baseX + CGFloat(sin(time * 2 + phase + 1)) * 16, y: 165),
                         control2: CGPoint(x: baseX - CGFloat(sin(time * 2 + phase)) * 14, y: 188))
            tube(arm, body, width: 16)
        }
        // Head.
        fillStroke(ellipse(110, 92, 136, 128), body)
        for (x, y, r) in [(70.0, 70.0, 9.0), (150.0, 64.0, 7.0), (128.0, 40.0, 6.0), (86.0, 44.0, 5.0)] {
            context.fill(ellipse(x, y, r * 2, r * 2), with: .color(Color(hex: 0xB6A9FA)))
        }
        eye(88, 98, r: 14)
        eye(136, 98, r: 14)
        cheek(70, 124, r: 9)
        cheek(152, 124, r: 9)
        mouth(112, 126, w: 18)
    }

    // MARK: Jugnu the jellyfish

    mutating func jellyfish() {
        let glow = 0.35 + 0.2 * sin(time * 2)
        context.fill(ellipse(110, 100, 200, 170), with: .color(Color(hex: 0xE7C6FF).opacity(glow * 0.5)))
        context.fill(ellipse(110, 95, 160, 130), with: .color(Color(hex: 0xF4E3FF).opacity(glow * 0.6)))
        // Frilly arms and thin tentacles.
        for k in 0..<4 {
            let x = 64 + CGFloat(k) * 31
            var t = Path()
            t.move(to: CGPoint(x: x, y: 120))
            for step in 1...6 {
                let y = 120 + CGFloat(step) * 15
                let wave = CGFloat(sin(time * 2.4 + Double(step) * 0.8 + Double(k))) * 8
                t.addLine(to: CGPoint(x: x + wave, y: y))
            }
            tube(t, k.isMultiple(of: 2) ? Theme.pink : Color(hex: 0xC9C0F7), width: 7)
        }
        // Bell, gently pulsing.
        let pulse = 1 + 0.05 * CGFloat(sin(time * 2.4))
        var bell = Path()
        bell.move(to: CGPoint(x: 110 - 72 * pulse, y: 122))
        bell.addCurve(to: CGPoint(x: 110 + 72 * pulse, y: 122),
                      control1: CGPoint(x: 110 - 76 * pulse, y: 20), control2: CGPoint(x: 110 + 76 * pulse, y: 20))
        // Scalloped edge.
        let scallops = 6
        for k in 0..<scallops {
            let x0 = 110 + 72 * pulse - CGFloat(k) * (144 * pulse / CGFloat(scallops))
            let x1 = x0 - 144 * pulse / CGFloat(scallops)
            bell.addQuadCurve(to: CGPoint(x: x1, y: 122), control: CGPoint(x: (x0 + x1) / 2, y: 134))
        }
        bell.closeSubpath()
        fillStroke(bell, Color(hex: 0xD9B8FF))
        context.fill(ellipse(82, 62, 26, 16, angle: -0.5), with: .color(.white.opacity(0.6)))
        eye(92, 88, r: 11)
        eye(130, 88, r: 11)
        cheek(76, 108, r: 8)
        cheek(146, 108, r: 8)
        mouth(111, 108, w: 14)
    }
}

/// The guide with a speech bubble: used in the story, the build screen and
/// the first look at the tank.
struct GuideSpeaker: View {
    var kind: GuideKind
    var text: String
    var time: Double
    var talking: Bool
    var size: CGFloat = 180
    var fontSize: CGFloat = 22

    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue

    /// The mouth moves only while the voice is really playing (the screens'
    /// own timings are guesses, and the mouth used to keep going after the
    /// voice had stopped). With "bubbles" instead of a voice, the guess is used.
    private var mouthMoving: Bool {
        if GuideVoiceMode(rawValue: voiceRaw) == .bubbles { return talking }
        return GuideVoice.shared.isSpeaking
    }

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            GuideCharacterView(kind: kind, time: time, talking: mouthMoving, size: size)
            SpeechBubble(text: text, fontSize: fontSize)
                .frame(maxWidth: 520, alignment: .leading)
                .id(text)
                .transition(.scale(scale: 0.85, anchor: .leading).combined(with: .opacity))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A friendly cartoon pointing hand (white glove, navy outline) that bobs
/// towards what the guide is showing.
struct PointingHand: View {
    enum Direction { case left, right, up, down }
    var direction: Direction = .right
    var size: CGFloat = 64
    var time: Double

    private var symbol: String {
        switch direction {
        case .left: "hand.point.left"
        case .right: "hand.point.right"
        case .up: "hand.point.up"
        case .down: "hand.point.down"
        }
    }

    var body: some View {
        let bob = CGFloat(sin(time * 5)) * size * 0.14
        ZStack {
            Image(systemName: symbol + ".fill")
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(.white)
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(Theme.ink)
        }
        .shadow(color: .black.opacity(0.35), radius: 6, y: 4)
        .offset(x: direction == .right ? bob : direction == .left ? -bob : 0,
                y: direction == .down ? bob : direction == .up ? -bob : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

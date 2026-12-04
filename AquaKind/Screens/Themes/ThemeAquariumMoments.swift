import SwiftUI

/// A brand-new theme aquarium arrives (docs/Theme_Christmas.md §6): the empty
/// glass fills with water from the bottom up, the theme's look shows through,
/// and a calm voice says "This is your Christmas aquarium. Let's fill it!".
/// About 3 seconds, no buttons. Then "What shall we make?" rises by itself.
struct ThemeArrivalView: View {
    let theme: ThemeDay
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var level: CGFloat = 0
    @State private var titleShown = false
    @State private var narrator = ThemeNarrator()

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack(alignment: .top) {
                // The empty part of the glass: dark, shrinking as the water rises.
                Color(hex: 0x0B1626).opacity(0.82)
                    .frame(height: max(0, h * (1 - level)))
                    .overlay(alignment: .bottom) {
                        // The water's surface.
                        Capsule().fill(.white.opacity(0.75)).frame(height: 5).offset(y: 2)
                    }
                    .frame(maxHeight: .infinity, alignment: .top)

                VStack(spacing: 10) {
                    Text("\(theme.emoji)  Your \(theme.name) aquarium")
                        .font(Theme.font(44, .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                    Text("empty, and waiting for you")
                        .font(Theme.font(24, .bold))
                        .foregroundStyle(.white.opacity(0.85))
                        .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(titleShown ? 1 : 0.85)
                .opacity(titleShown ? 1 : 0)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(true)
        .accessibilityElement(children: .combine)
        .task {
            SoundPlayer.shared.play(.whoosh, volume: 0.5)
            withAnimation(reduceMotion ? .easeOut(duration: 0.3) : .easeInOut(duration: 1.6)) { level = 1 }
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.3 : 1.2))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { titleShown = true }
            SoundPlayer.shared.play(.sparkle, volume: 0.6)
            narrator.say(theme.arrivalLine)
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation(.easeIn(duration: 0.3)) { titleShown = false }
            try? await Task.sleep(for: .seconds(0.3))
            onDone()
        }
        .onDisappear { narrator.stop() }
    }
}

extension ThemeDay {
    /// Said once when the fresh aquarium fills up.
    var arrivalLine: String {
        creative?.arrivalLine ?? "This is your \(name) aquarium. Let's fill it!"
    }
}

/// A theme aquarium's own extras over the water (themes with creative
/// guidance): a string of little lights along the top of the glass, and its
/// one moment (⭐ Lights for Christmas): the lights switch on one by one, a
/// big paper star glows at the top and the snow falls faster. About 8 s.
struct ThemeMomentLayer: View {
    let theme: ThemeDay
    /// When the moment button was tapped (nil = never).
    let start: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let length: Double = 8
    private let bulbs = 15

    var body: some View {
        TimelineView(.animation(paused: reduceMotion && start == nil)) { timeline in
            let now = timeline.date
            let t = now.timeIntervalSinceReferenceDate
            let age = start.map { now.timeIntervalSince($0) } ?? .infinity
            let playing = age >= 0 && age < Self.length
            GeometryReader { geo in
                ZStack(alignment: .top) {
                    // Gentle snow all the time, melting into sparkles near the sand.
                    if let falling = theme.creative?.falling, !playing {
                        ambient(falling, size: geo.size, t: reduceMotion ? 0 : t)
                    }
                    lights(width: geo.size.width, t: t, age: playing ? age : nil)
                    if playing {
                        snow(size: geo.size, t: t, age: age)
                        star(age: age, t: t)
                            .padding(.top, 70)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: start) { _, new in
            guard new != nil else { return }
            SoundPlayer.shared.play(.sparkle, volume: 0.7)
            Task {
                try? await Task.sleep(for: .seconds(Self.length - 1.5))
                SoundPlayer.shared.play(.yay, volume: 0.5)
            }
        }
    }

    /// The fairy lights: dim, twinkling softly; in the moment they come on one by one.
    private func lights(width: CGFloat, t: Double, age: Double?) -> some View {
        let colours = theme.colours.isEmpty ? [0xFFC93C] : theme.colours
        return ZStack(alignment: .top) {
            // The wire, sagging a little between hooks.
            Path { p in
                p.move(to: CGPoint(x: 0, y: 16))
                let step = width / 3
                for i in 0..<3 {
                    let x0 = CGFloat(i) * step
                    p.addQuadCurve(to: CGPoint(x: x0 + step, y: 16), control: CGPoint(x: x0 + step / 2, y: 46))
                }
            }
            .stroke(Color(hex: 0x2E4A3A).opacity(0.7), lineWidth: 2.5)

            ForEach(0..<bulbs, id: \.self) { i in
                let f = (CGFloat(i) + 0.5) / CGFloat(bulbs)
                let x = width * f
                // Along the sag of its third of the wire.
                let local = (f * 3).truncatingRemainder(dividingBy: 1)
                let y = 16 + 30 * 4 * local * (1 - local) * 0.5 + 6
                let lit: Double = {
                    guard let age else { return 0.35 + 0.15 * sin(t * 1.3 + Double(i)) }
                    return age > Double(i) * 0.18 ? 1 : 0.25
                }()
                Circle()
                    .fill(Color(hex: UInt32(colours[i % colours.count])))
                    .frame(width: 14, height: 18)
                    .shadow(color: Color(hex: UInt32(colours[i % colours.count])).opacity(lit), radius: 10 * lit)
                    .opacity(0.4 + 0.6 * lit)
                    .position(x: x, y: y)
            }
        }
        .frame(width: width, height: 80, alignment: .top)
    }

    /// The big paper star: grows in after the lights, glows, then fades.
    private func star(age: Double, t: Double) -> some View {
        let grow = min(1, max(0, (age - 2.6) / 0.8))
        let fade = min(1, max(0, (Self.length - age) / 0.8))
        return Text("🌟")
            .font(.system(size: 120))
            .shadow(color: Color(hex: 0xFFC93C).opacity(0.9), radius: 30)
            .scaleEffect(0.4 + 0.6 * grow + 0.05 * sin(t * 2.2))
            .rotationEffect(.degrees(sin(t * 0.9) * 6))
            .opacity(grow * fade)
            .frame(maxWidth: .infinity)
    }

    /// The everyday snow: a few slow flakes drifting down, melting into a
    /// sparkle just above the sand.
    private func ambient(_ flake: String, size: CGSize, t: Double) -> some View {
        ZStack {
            ForEach(0..<14, id: \.self) { i in
                let seed = Double(i) * 0.618
                let speed = 0.025 + 0.015 * (seed * 3.1).truncatingRemainder(dividingBy: 1)
                let fall = (t * speed + seed).truncatingRemainder(dividingBy: 1)
                let x = size.width * (seed * 1.37).truncatingRemainder(dividingBy: 1) + sin(t * 0.7 + seed * 5) * 26
                let melting = fall > 0.82
                Text(melting ? "✨" : flake)
                    .font(.system(size: 18 + 12 * (seed * 2.3).truncatingRemainder(dividingBy: 1)))
                    .position(x: x, y: size.height * 0.84 * fall)
                    .opacity(melting ? (1 - fall) / 0.18 * 0.8 : 0.7)
            }
        }
    }

    /// Snow falling faster, melting into sparkles near the sand.
    private func snow(size: CGSize, t: Double, age: Double) -> some View {
        let fade = min(1, age / 0.6) * min(1, max(0, (Self.length - age) / 1))
        return ZStack {
            ForEach(0..<28, id: \.self) { i in
                let seed = Double(i) * 0.618
                let speed = 0.12 + 0.08 * (seed * 3.1).truncatingRemainder(dividingBy: 1)
                let fall = (t * speed + seed).truncatingRemainder(dividingBy: 1)
                let x = size.width * (seed * 1.37).truncatingRemainder(dividingBy: 1) + sin(t + seed * 5) * 20
                Text(fall > 0.85 ? "✨" : "❄️")
                    .font(.system(size: 22 + 14 * (seed * 2.3).truncatingRemainder(dividingBy: 1)))
                    .position(x: x, y: size.height * fall)
                    .opacity(fade * (fall > 0.85 ? (1 - fall) / 0.15 : 1))
            }
        }
    }
}

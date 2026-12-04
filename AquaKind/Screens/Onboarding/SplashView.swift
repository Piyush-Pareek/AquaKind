import SwiftUI

/// The first thing on every launch: the AquaKind logo pops up out of the
/// water with bubbles, then the game starts. Tap to skip.
struct SplashView: View {
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var finished = false

    private let length = 2.6

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            // Pops in with an overshoot, then floats gently.
            let grow = min(1, t / 0.8)
            let pop = reduceMotion ? 1 : (grow < 1 ? 1 - pow(1 - grow, 3) * cos(grow * 7) : 1)
            ZStack {
                LinearGradient(colors: [Theme.cream, Theme.paleWater], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                bubbles(t)
                Image("AquaKindLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 640)
                    .scaleEffect(max(0.01, pop))
                    .offset(y: reduceMotion ? 0 : sin(t * 1.8) * 6)
                    .opacity(min(1, t / 0.25))
                    .accessibilityLabel("AquaKind")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .task {
            SoundPlayer.shared.play(.bubble, volume: 0.6)
            try? await Task.sleep(for: .seconds(0.7))
            SoundPlayer.shared.play(.sparkle, volume: 0.5)
            try? await Task.sleep(for: .seconds(length - 0.7))
            finish()
        }
        .statusBarHidden()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onDone()
    }

    private func bubbles(_ t: Double) -> some View {
        GeometryReader { geo in
            ForEach(0..<14, id: \.self) { k in
                let speed = 0.12 + Double(k % 5) * 0.035
                let rise = (t * speed + Double(k) * 0.17).truncatingRemainder(dividingBy: 1.2)
                let r = CGFloat(6 + (k * 7) % 16)
                let across: Double = 0.06 + Double((k * 37) % 88) / 100
                let x = Double(geo.size.width) * across + sin(t * 1.5 + Double(k)) * 8
                let y = Double(geo.size.height) * (1.1 - rise)
                Circle()
                    .stroke(Theme.waterDeep.opacity(0.5), lineWidth: 2.5)
                    .background(Circle().fill(.white.opacity(0.5)))
                    .frame(width: r * 2, height: r * 2)
                    .position(x: x, y: y)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

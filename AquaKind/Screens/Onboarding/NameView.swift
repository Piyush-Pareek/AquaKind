import SwiftUI

/// Onboarding 1: Bubbles, washed out of his river, asks the child's name.
/// Prototype: 1-Onboarding-01-name.html
struct NameView: View {
    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typed = ""
    @FocusState private var fieldFocused: Bool

    private var cleaned: String? { GameRules.cleanedName(typed) }
    private var showError: Bool { !typed.trimmingCharacters(in: .whitespaces).isEmpty && cleaned == nil }

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.designScale
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    TankBackdrop(style: .plain, time: t)

                    SpeechBubble(text: "Hi! I'm Bubbles. The big rain washed me out of my river… What's your name?", fontSize: 22 * s)
                        .frame(maxWidth: 360 * s, alignment: .leading)
                        .position(geo.size.fromDesign(240, 115))

                    GlassWithFish(time: reduceMotion ? 0 : t)
                        .scaleEffect(s)
                        .position(geo.size.fromDesign(255, 430))

                    // Sits high enough that the keyboard never covers "Next".
                    nameCard(scale: s)
                        .frame(width: 470 * s)
                        .position(geo.size.fromDesign(830, 250))
                }
            }
        }
        .ignoresSafeArea()
    }

    private func nameCard(scale s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14 * s) {
            Text("What's your name?")
                .font(Theme.font(38 * s))
            Text("Only your first name. It stays on this iPad.")
                .font(Theme.font(17 * s, .bold))
                .foregroundStyle(Theme.ink.opacity(0.75))

            TextField("Your name", text: $typed)
                .font(Theme.font(28 * s, .bold))
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($fieldFocused)
                .onSubmit(submit)
                .padding(.horizontal, 18)
                .frame(height: 64 * s)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                .accessibilityLabel("Your first name")

            Text("Letters only, up to \(GameRules.maxNameLength).")
                .font(Theme.font(16 * s, .bold))
                .foregroundStyle(Theme.alertRed)
                .opacity(showError ? 1 : 0)
                .accessibilityHidden(!showError)

            Button("Next", action: submit)
                .buttonStyle(.chunky)
                .disabled(cleaned == nil)
        }
        .foregroundStyle(Theme.ink)
        .padding(30 * s)
        .chunkyCard()
    }

    private func submit() {
        guard cleaned != nil else { return }
        withAnimation(.easeInOut(duration: 0.4)) {
            _ = game.setName(typed)
        }
    }
}

/// The cup of water Bubbles arrives in: still white after the rain.
private struct GlassWithFish: View {
    var time: Double

    var body: some View {
        ZStack {
            CupShape()
                .fill(Theme.paleWater.opacity(0.6))
            CupShape()
                .fill(Theme.waterMid.opacity(0.55))
                .mask(alignment: .bottom) { Rectangle().frame(height: 150) }
            BubblesFishView(paint: FishPaint(), scale: 0.55, time: time)
                .offset(x: sin(time * 0.9) * 10, y: 22 + sin(time * 2.1) * 4)
            CupShape()
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: Theme.outline, lineJoin: .round))
        }
        .frame(width: 210, height: 230)
    }
}

nonisolated private struct CupShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - 16, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + 16, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

#Preview(traits: .landscapeLeft) {
    NameView()
        .environment(GameState(store: .inMemory()))
}

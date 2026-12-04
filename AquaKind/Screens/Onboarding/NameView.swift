import SwiftUI

/// Onboarding 1: just the child's name (the story and Bubbles come next).
/// Prototype: 1-Onboarding-01-name.html
struct NameView: View {
    @Environment(GameState.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typed = ""
    @State private var avatar: String? = "guide:turtle"
    @FocusState private var fieldFocused: Bool

    private var cleaned: String? { GameRules.cleanedName(typed) }
    private var showError: Bool { !typed.trimmingCharacters(in: .whitespaces).isEmpty && cleaned == nil }

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.designScale
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    // A beautiful aquarium behind everything: plants, rocks,
                    // coral and a few fish swimming by.
                    TankBackdrop(style: .decorated, time: t, aquariumWalls: true)
                    SwimmingByFish(time: t)
                        .allowsHitTesting(false)

                    // Our logo in a driftwood frame, top middle. It steps aside
                    // while typing so the keyboard never hides "Next".
                    LogoFrame(scale: s)
                        .offset(y: reduceMotion ? 0 : CGFloat(sin(t * 1.6)) * 5 * s)
                        .position(geo.size.fromDesign(597, 150))
                        .opacity(fieldFocused ? 0 : 1)
                        .scaleEffect(fieldFocused ? 0.8 : 1)
                        .accessibilityHidden(true)

                    // One card in the middle: your picture and your name, together.
                    nameCard(time: t, scale: s)
                        .frame(width: 640 * s)
                        .position(geo.size.fromDesign(597, fieldFocused ? 215 : 520))
                }
                .animation(.spring(duration: 0.45), value: fieldFocused)
            }
        }
        .ignoresSafeArea()
    }

    private func nameCard(time t: Double, scale s: CGFloat) -> some View {
        VStack(spacing: 16 * s) {
            // Your picture: a sea character or a photo (shown on your profile).
            VStack(spacing: 8 * s) {
                AvatarView(avatar: avatar, name: typed.isEmpty ? "?" : typed, size: 96 * s, time: t)
                    .overlay(Circle().strokeBorder(Theme.sunshine, lineWidth: 5))
                AvatarPicker(avatar: $avatar, time: t, scale: s * 0.8, framed: false)
            }

            VStack(spacing: 6 * s) {
                Text("What's your name?")
                    .font(Theme.font(40 * s))
                Text("Only your first name. It stays on this iPad.")
                    .font(Theme.font(18 * s, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.7))
            }

            // The name and "Next" side by side.
            HStack(spacing: 14 * s) {
                TextField("Your name", text: $typed)
                    .font(Theme.font(32 * s, .bold))
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused($fieldFocused)
                    .onSubmit(submit)
                    .padding(.horizontal, 18)
                    .frame(height: 72 * s)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                    .accessibilityLabel("Your first name")
                Button("Next ▸", action: submit)
                    .buttonStyle(.chunky)
                    .disabled(cleaned == nil)
            }

            Text("Letters only, up to \(GameRules.maxNameLength).")
                .font(Theme.font(16 * s, .bold))
                .foregroundStyle(Theme.alertRed)
                .opacity(showError ? 1 : 0)
                .accessibilityHidden(!showError)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 30 * s)
        .padding(.top, 26 * s)
        .padding(.bottom, 14 * s)
        .chunkyCard()
    }

    private func submit() {
        guard cleaned != nil else { return }
        game.setAvatar(avatar)
        withAnimation(.easeInOut(duration: 0.4)) {
            _ = game.setName(typed)
        }
    }
}


#Preview(traits: .landscapeLeft) {
    NameView()
        .environment(GameState(store: .inMemory()))
}

/// Our logo in a driftwood frame, with sandy paper inside and a few shells
/// tucked in the corners: a natural, beach-found look.
private struct LogoFrame: View {
    var scale: CGFloat

    var body: some View {
        let s = scale
        let shape = RoundedRectangle(cornerRadius: 30 * s, style: .continuous)
        Image("AquaKindLogo")
            .resizable()
            .scaledToFit()
            .frame(width: 250 * s, height: 160 * s)
            .padding(.horizontal, 34 * s)
            .padding(.vertical, 22 * s)
            .background(
                shape.fill(LinearGradient(colors: [Color(hex: 0xFBF3DF), Color(hex: 0xEFDDB8)],
                                          startPoint: .top, endPoint: .bottom))
                    .overlay(SandGrains().clipShape(shape))
            )
            // The driftwood: warm browns with a light edge, like wood washed by the sea.
            .overlay(
                shape.strokeBorder(LinearGradient(colors: [Color(hex: 0xC08A5A), Color(hex: 0x8A5A32), Color(hex: 0xB07A4A), Color(hex: 0x7A4A24)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing),
                                   lineWidth: 16 * s)
            )
            .overlay(shape.inset(by: 15 * s).stroke(Color(hex: 0x5C3A1E).opacity(0.5), lineWidth: 2 * s))
            .overlay(shape.stroke(Color(hex: 0x5C3A1E), lineWidth: 3 * s))
            .overlay(alignment: .topLeading) { Text("🐚").font(.system(size: 34 * s)).offset(x: -12 * s, y: -14 * s) }
            .overlay(alignment: .bottomTrailing) { Text("⭐").font(.system(size: 34 * s)).offset(x: 12 * s, y: 12 * s) }
            .overlay(alignment: .bottomLeading) { Text("🌿").font(.system(size: 30 * s)).offset(x: -10 * s, y: 10 * s) }
            .shadow(color: .black.opacity(0.25), radius: 14 * s, y: 8 * s)
    }
}

/// Tiny grains on the frame's sandy paper.
private struct SandGrains: View {
    var body: some View {
        Canvas { context, size in
            var rng = SeededGrains(seed: 7)
            for _ in 0..<160 {
                let x = rng.next() * size.width, y = rng.next() * size.height
                let r = 0.8 + rng.next() * 1.6
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                             with: .color(Color(hex: 0xB89466).opacity(0.25 + rng.next() * 0.25)))
            }
        }
        .allowsHitTesting(false)
    }
}

/// The same "random" grains every time (so the paper doesn't flicker).
private struct SeededGrains {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) % 10_000) / 10_000
    }
}

/// A few fish swimming slowly across the aquarium behind the name card.
private struct SwimmingByFish: View {
    var time: Double
    private let fish: [(emoji: String, y: CGFloat, speed: Double, size: CGFloat, phase: Double)] = [
        ("🐠", 0.30, 0.030, 54, 0.0), ("🐟", 0.62, 0.022, 44, 0.45),
        ("🐡", 0.78, 0.018, 46, 0.7), ("🐠", 0.46, 0.026, 36, 0.2),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(fish.indices, id: \.self) { i in
                let f = fish[i]
                // Even ones swim right, odd ones swim left; each wraps round.
                let p = (time * f.speed + f.phase).truncatingRemainder(dividingBy: 1)
                let right = i.isMultiple(of: 2)
                let x = (right ? p : 1 - p) * (geo.size.width + 160) - 80
                Text(f.emoji)
                    .font(.system(size: f.size))
                    .scaleEffect(x: right ? -1 : 1, y: 1)
                    .position(x: x, y: geo.size.height * f.y + CGFloat(sin(time * 1.2 + Double(i))) * 10)
                    .opacity(0.85)
            }
        }
        .accessibilityHidden(true)
    }
}

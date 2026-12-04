import SwiftUI

/// Before the dive: walk through the shrinking door, put on the diving suit
/// piece by piece, then jump into your own aquarium.
/// The 3D tank loads behind this, so the dive is ready when you land.
struct DiveIntro: View {
    var fishName: String
    var onDone: () -> Void

    enum Phase { case door, suit, jump }
    enum SuitPart: CaseIterable, Identifiable {
        case wetsuit, mask, tank, flippers
        var id: Self { self }
        var title: String {
            switch self {
            case .wetsuit: "Wetsuit"
            case .mask: "Mask"
            case .tank: "Air tank"
            case .flippers: "Flippers"
            }
        }
        var systemImage: String {
            switch self {
            case .wetsuit: "tshirt.fill"
            case .mask: "eyeglasses"
            case .tank: "capsule.portrait.fill"
            case .flippers: "shoeprints.fill"
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: Phase = .door
    @State private var worn: Set<SuitPart> = []
    // The kid, in the 1194 × 834 design space.
    @State private var kidX: CGFloat = 640
    @State private var kidY: CGFloat = 600
    @State private var kidScale: CGFloat = 1
    @State private var kidTurn: Double = 0
    @State private var sparkle = false
    @State private var splash = false
    @State private var busy = false

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.designScale
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    room
                    if phase == .door { door(time: t) }
                    tank(time: t)
                    KidFigure(worn: worn, time: busy ? 0 : t)
                        .scaleEffect(kidScale)
                        .rotationEffect(.degrees(kidTurn))
                        .position(x: kidX, y: kidY)
                    if sparkle {
                        Text("✨").font(.system(size: 90)).position(x: 250, y: 470).transition(.scale.combined(with: .opacity))
                    }
                    if splash {
                        ForEach(0..<6, id: \.self) { i in
                            Circle().stroke(.white, lineWidth: 6)
                                .frame(width: 60 + CGFloat(i) * 60, height: 24 + CGFloat(i) * 20)
                                .position(x: 860, y: 360)
                                .opacity(1 - Double(i) / 7)
                        }
                    }
                    panel.frame(width: 470).position(x: 330, y: 150)
                    Button("Skip", action: onDone)
                        .buttonStyle(.chunkySecondary)
                        .position(x: 1110, y: 50)
                }
                .frame(width: Theme.designSize.width, height: Theme.designSize.height)
                .scaleEffect(s)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .background(Color(hex: 0xFFF1D6))
        .ignoresSafeArea()
        .sensoryFeedback(.impact(weight: .light), trigger: worn.count)
    }

    // MARK: The room, the door and the tank

    private var room: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Color(hex: 0xFFF1D6)).frame(width: 1194, height: 834)
            Rectangle().fill(Color(hex: 0xD9A877)).frame(width: 1194, height: 150).position(x: 597, y: 759)
            Rectangle().fill(Theme.ink).frame(width: 1194, height: 4).position(x: 597, y: 684)
        }
        .accessibilityHidden(true)
    }

    private func door(time: Double) -> some View {
        ZStack {
            UnevenRoundedRectangle(topLeadingRadius: 90, bottomLeadingRadius: 0, bottomTrailingRadius: 0,
                                   topTrailingRadius: 90, style: .continuous)
                .fill(Theme.violet)
                .overlay(UnevenRoundedRectangle(topLeadingRadius: 90, bottomLeadingRadius: 0, bottomTrailingRadius: 0,
                                                topTrailingRadius: 90, style: .continuous)
                    .strokeBorder(Theme.ink, lineWidth: 5))
                .frame(width: 180, height: 330)
            Circle().fill(Theme.sunshine).overlay(Circle().stroke(Theme.ink, lineWidth: 3))
                .frame(width: 22, height: 22).offset(x: 55, y: 20)
            Text("✨").font(.system(size: 34)).offset(y: -110 + sin(time * 2) * 6)
            Text("Shrinking\nDoor").font(Theme.font(20)).multilineTextAlignment(.center)
                .foregroundStyle(.white).offset(y: -40)
        }
        .position(x: 250, y: 520)
        .accessibilityLabel("The shrinking door")
    }

    /// The aquarium: normal size at first, giant once you're tiny.
    private func tank(time: Double) -> some View {
        let giant = phase != .door
        return ZStack {
            RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0xEAF8FD))
            RoundedRectangle(cornerRadius: 20).fill(Theme.waterMid.opacity(0.8)).padding(.top, giant ? 60 : 30)
            Text("🐠").font(.system(size: giant ? 80 : 40)).offset(x: sin(time * 0.6) * 60, y: 10)
            Text("🐟").font(.system(size: giant ? 60 : 30)).offset(x: cos(time * 0.5) * 80, y: 70)
            Text("🌿").font(.system(size: giant ? 90 : 44)).offset(x: -90, y: giant ? 150 : 70)
            RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.ink, lineWidth: 6)
        }
        .frame(width: giant ? 520 : 280, height: giant ? 620 : 220)
        .position(x: giant ? 900 : 950, y: giant ? 380 : 574)
        .animation(.spring(duration: 0.8), value: giant)
        .accessibilityLabel(giant ? "Your aquarium, giant now that you're tiny" : "Your aquarium")
    }

    // MARK: What to do

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch phase {
            case .door:
                Text("Let's visit \(fishName)!").font(Theme.font(28))
                Text("Walk through the shrinking door to become fish-sized.").font(Theme.font(18, .bold))
                Button("Walk through the door", action: walkThrough).buttonStyle(.chunky).disabled(busy)
            case .suit:
                Text("You're tiny! Suit up 🤿").font(Theme.font(28))
                Text("Tap each piece to put it on.").font(Theme.font(18, .bold))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(SuitPart.allCases) { part in
                        Button { wear(part) } label: {
                            Label(part.title, systemImage: worn.contains(part) ? "checkmark.circle.fill" : part.systemImage)
                                .font(Theme.font(17, .bold))
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(Capsule().fill(worn.contains(part) ? Theme.mint : .white))
                                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(worn.contains(part) ? .isSelected : [])
                    }
                }
            case .jump:
                Text("Ready, diver!").font(Theme.font(28))
                Text("Climb up and jump into your aquarium.").font(Theme.font(18, .bold))
                Button("Jump in! 💦", action: jumpIn).buttonStyle(.chunky).disabled(busy)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(22)
        .chunkyCard(cornerRadius: 26, shadow: 6)
    }

    // MARK: The three moments

    private func walkThrough() {
        busy = true
        SoundPlayer.shared.play(.whoosh)
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 1.1)) { kidX = 250; kidY = 560 }
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : 1.1))
            withAnimation(.spring(duration: 0.4)) { sparkle = true }
            SoundPlayer.shared.play(.sparkle)
            withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.9)) { kidScale = 0.55 }
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : 0.9))
            withAnimation(.easeInOut(duration: 0.6)) {
                sparkle = false
                phase = .suit
                kidX = 420
                kidY = 600
                kidScale = 1.15
            }
            busy = false
        }
    }

    private func wear(_ part: SuitPart) {
        guard !worn.contains(part) else { return }
        SoundPlayer.shared.play(.bubble, volume: 0.6)
        withAnimation(.spring(duration: 0.35)) { _ = worn.insert(part) }
        if worn.count == SuitPart.allCases.count {
            Task {
                try? await Task.sleep(for: .seconds(0.6))
                withAnimation(.spring(duration: 0.4)) { phase = .jump }
            }
        }
    }

    private func jumpIn() {
        busy = true
        SoundPlayer.shared.play(.whoosh)
        // Up the side of the tank…
        withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.7)) { kidX = 640; kidY = 250 }
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : 0.7))
            // …a little flip, and splash!
            withAnimation(.easeIn(duration: reduceMotion ? 0.2 : 0.6)) {
                kidX = 860
                kidY = 420
                kidTurn = 160
                kidScale = 0.8
            }
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : 0.6))
            SoundPlayer.shared.play(.bubble)
            withAnimation(.easeOut(duration: 0.4)) { splash = true }
            try? await Task.sleep(for: .seconds(0.6))
            onDone()
        }
    }
}

/// A simple drawn kid. Each diving-suit piece appears as it's put on.
private struct KidFigure: View {
    var worn: Set<DiveIntro.SuitPart>
    var time: Double

    private let skin = Color(hex: 0xE8B48C)
    private let suit = Color(hex: 0x1F6F8B)

    var body: some View {
        let bob = sin(time * 3) * 3
        ZStack {
            // Air tank on the back.
            if worn.contains(.tank) {
                Capsule().fill(Theme.sunshine).overlay(Capsule().stroke(Theme.ink, lineWidth: 3))
                    .frame(width: 34, height: 90).offset(x: -34, y: -6)
            }
            // Legs.
            ForEach([-14.0, 14.0], id: \.self) { x in
                RoundedRectangle(cornerRadius: 8)
                    .fill(worn.contains(.wetsuit) ? suit : skin)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.ink, lineWidth: 3))
                    .frame(width: 20, height: 62).offset(x: x, y: 62)
            }
            // Feet or flippers.
            ForEach([-16.0, 16.0], id: \.self) { x in
                if worn.contains(.flippers) {
                    Ellipse().fill(Theme.coral).overlay(Ellipse().stroke(Theme.ink, lineWidth: 3))
                        .frame(width: 46, height: 18).offset(x: x * 1.4, y: 98)
                } else {
                    Capsule().fill(Theme.ink).frame(width: 24, height: 12).offset(x: x, y: 95)
                }
            }
            // Body and arms.
            RoundedRectangle(cornerRadius: 18)
                .fill(worn.contains(.wetsuit) ? suit : Theme.coral)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.ink, lineWidth: 3))
                .frame(width: 66, height: 80).offset(y: 0)
            ForEach([-40.0, 40.0], id: \.self) { x in
                Capsule().fill(worn.contains(.wetsuit) ? suit : skin)
                    .overlay(Capsule().stroke(Theme.ink, lineWidth: 3))
                    .frame(width: 18, height: 60).rotationEffect(.degrees(x > 0 ? -12 : 12)).offset(x: x, y: 4)
            }
            // Head.
            Circle().fill(skin).overlay(Circle().stroke(Theme.ink, lineWidth: 3))
                .frame(width: 70, height: 70).offset(y: -72)
            Capsule().fill(Color(hex: 0x3B2A20)).frame(width: 66, height: 26).offset(y: -98)
            if worn.contains(.mask) {
                RoundedRectangle(cornerRadius: 12).fill(Theme.paleWater.opacity(0.85))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.ink, lineWidth: 3))
                    .frame(width: 58, height: 26).offset(y: -76)
                Capsule().fill(Theme.sunshine).overlay(Capsule().stroke(Theme.ink, lineWidth: 2))
                    .frame(width: 8, height: 40).offset(x: 34, y: -84)
            } else {
                HStack(spacing: 16) {
                    Circle().fill(Theme.ink).frame(width: 8)
                    Circle().fill(Theme.ink).frame(width: 8)
                }
                .offset(y: -76)
            }
            Capsule().fill(Theme.ink).frame(width: 18, height: 4).offset(y: -56)
        }
        .frame(width: 140, height: 230)
        .offset(y: bob)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(worn.count == DiveIntro.SuitPart.allCases.count ? "You, in your diving suit" : "You")
    }
}

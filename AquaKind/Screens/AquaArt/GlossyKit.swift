import SwiftUI

// Toy-like buttons for Create: glossy, round, a white rim, a soft shadow,
// a picture first and (at most) one short word. They squish when pressed.

/// Squishes a little and springs back.
struct SquishStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

/// A glossy blob of colour: lighter at the top, a shine near the top, a white rim.
struct GlossyBlob<S: InsettableShape>: View {
    var shape: S
    var tint: Color

    var body: some View {
        shape
            .fill(LinearGradient(colors: [tint.mix(with: .white, by: 0.35), tint, tint.mix(with: .black, by: 0.12)],
                                 startPoint: .top, endPoint: .bottom))
            // The shine, on the top half.
            .overlay(
                shape
                    .fill(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0)],
                                         startPoint: .top, endPoint: .center))
                    .padding(5)
            )
            .overlay(shape.strokeBorder(.white, lineWidth: 3))
            .shadow(color: tint.mix(with: .black, by: 0.5).opacity(0.35), radius: 4, y: 4)
    }
}

/// A round glossy button with a symbol, and an optional word underneath.
struct GlossyCircleButton: View {
    var symbol: String
    var tint: Color
    var size: CGFloat = 60
    var caption: String? = nil
    var isSelected = false
    /// Read aloud when there's no caption.
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    GlossyBlob(shape: Circle(), tint: tint)
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.42, weight: .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                }
                .frame(width: size, height: size)
                .overlay {
                    if isSelected {
                        Circle().strokeBorder(Theme.sunshine, lineWidth: 4).padding(-6)
                    }
                }
                .scaleEffect(isSelected ? 1.08 : 1)
                if let caption {
                    Text(caption)
                        .font(Theme.font(14, .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }
            }
        }
        .buttonStyle(SquishStyle())
        .animation(.spring(duration: 0.3), value: isSelected)
        .accessibilityLabel(caption ?? label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The one big "go" button: a glossy green pill with a word (and a symbol).
struct GlossyPillButton: View {
    var title: String
    var symbol: String? = nil
    var tint: Color = Color(hex: 0x4CC15A)
    var height: CGFloat = 64
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let symbol { Image(systemName: symbol).font(.system(size: height * 0.36, weight: .heavy)) }
                Text(title).font(Theme.font(height * 0.4, .heavy))
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            .padding(.horizontal, height * 0.55)
            .frame(height: height)
            .background(GlossyBlob(shape: Capsule(), tint: tint))
        }
        .buttonStyle(SquishStyle())
    }
}

/// A big round bubble with a picture inside and its name underneath
/// ("What shall we make?").
struct BubbleChoice<Art: View>: View {
    var title: String
    var tint: Color
    @ViewBuilder var art: () -> Art
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack {
                    GlossyBlob(shape: Circle(), tint: tint)
                    art()
                        .frame(width: 104, height: 104)
                        .clipShape(Circle())
                }
                .frame(width: 140, height: 140)
                Text(title)
                    .font(Theme.font(22, .heavy))
                    .foregroundStyle(Theme.ink.opacity(0.75))
            }
        }
        .buttonStyle(SquishStyle())
        .accessibilityLabel(title)
    }
}

/// A pink ribbon with a question on it.
struct RibbonTitle: View {
    var text: String

    var body: some View {
        Text(text)
            .font(Theme.font(26, .heavy))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
            .padding(.horizontal, 44)
            .frame(height: 58)
            .background(RibbonShape().fill(LinearGradient(colors: [Color(hex: 0xFF8FB8), Theme.hotPink],
                                                          startPoint: .top, endPoint: .bottom)))
            .overlay(RibbonShape().stroke(.white, lineWidth: 3))
            .rotationEffect(.degrees(-2))
            .shadow(color: Theme.hotPink.opacity(0.4), radius: 4, y: 3)
    }
}

/// A banner with notched ends.
nonisolated struct RibbonShape: Shape {
    func path(in r: CGRect) -> Path {
        let notch: CGFloat = 18
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - notch, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + notch, y: r.midY))
        p.closeSubpath()
        return p
    }
}

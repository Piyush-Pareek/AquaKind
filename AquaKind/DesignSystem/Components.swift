import SwiftUI

// MARK: - Chunky button (.btn and .btn2 in the HTML)

/// The thick-outlined, pressable button used across AquaKind.
/// It sits on a solid navy "shadow" and sinks into it when pressed.
struct ChunkyButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        ChunkyButtonBody(configuration: configuration, kind: kind)
    }
}

private struct ChunkyButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: ChunkyButtonStyle.Kind
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let depth: CGFloat = kind == .primary ? 6 : 5
        let pressed = configuration.isPressed && isEnabled
        let fill = kind == .primary ? Theme.sunshine : Color.white

        configuration.label
            .font(Theme.font(kind == .primary ? 24 : 20))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, kind == .primary ? 30 : 24)
            .frame(minHeight: kind == .primary ? 60 : 52)
            .background(Capsule().fill(isEnabled ? fill : Theme.rockLight))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
            .background(Capsule().fill(Theme.ink).offset(y: pressed ? 0 : depth))
            .offset(y: pressed ? depth : 0)
            .opacity(isEnabled ? 1 : 0.7)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == ChunkyButtonStyle {
    static var chunky: ChunkyButtonStyle { ChunkyButtonStyle(kind: .primary) }
    static var chunkySecondary: ChunkyButtonStyle { ChunkyButtonStyle(kind: .secondary) }
}

// MARK: - Card (.card)

extension View {
    /// Cream panel with a navy outline and a solid drop shadow.
    func chunkyCard(cornerRadius: CGFloat = 34, shadow: CGFloat = 8) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(shape.fill(Theme.cream))
            .overlay(shape.strokeBorder(Theme.ink, lineWidth: Theme.outline))
            .background(shape.fill(Theme.ink).offset(y: shadow))
    }
}

// MARK: - Speech bubble (.say)

/// What Bubbles says. The little tail points down-left towards the fish.
struct SpeechBubble: View {
    let text: String
    var fontSize: CGFloat = 24
    /// Typewriter effect: how many characters show. The rest keep their
    /// space (drawn invisible), so the bubble doesn't jump around.
    var visibleCount: Int? = nil

    private var shownText: AttributedString {
        var shown = AttributedString(text)
        if let visibleCount, visibleCount < text.count {
            let cut = shown.index(shown.startIndex, offsetByCharacters: max(0, visibleCount))
            shown[cut...].foregroundColor = .clear
        }
        return shown
    }

    var body: some View {
        Text(shownText)
            .font(Theme.font(fontSize))
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .padding(.bottom, BubbleShape.tailHeight) // room for the tail, inside the shape
            .background(
                BubbleShape()
                    .fill(.white)
                    .overlay(BubbleShape().stroke(Theme.ink, style: StrokeStyle(lineWidth: Theme.outline, lineJoin: .round)))
            )
            .accessibilityLabel("Bubbles says: \(text)")
    }
}

/// Rounded rectangle with a tail, drawn as one path so the outline has no seam.
nonisolated private struct BubbleShape: Shape {
    static let tailHeight: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - Self.tailHeight)
        let r = min(28, body.height / 2)
        let tailX = body.minX + 34
        var p = Path()
        p.move(to: CGPoint(x: body.minX + r, y: body.minY))
        p.addLine(to: CGPoint(x: body.maxX - r, y: body.minY))
        p.addArc(center: CGPoint(x: body.maxX - r, y: body.minY + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: body.maxX, y: body.maxY - r))
        p.addArc(center: CGPoint(x: body.maxX - r, y: body.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: tailX + 30, y: body.maxY))
        p.addLine(to: CGPoint(x: tailX - 10, y: rect.maxY))
        p.addLine(to: CGPoint(x: tailX, y: body.maxY))
        p.addLine(to: CGPoint(x: body.minX + r, y: body.maxY))
        p.addArc(center: CGPoint(x: body.minX + r, y: body.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: body.minX, y: body.minY + r))
        p.addArc(center: CGPoint(x: body.minX + r, y: body.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

// MARK: - Status pill (.pill)

/// Glanceable counters in the top-right: Moti, Taare, streak, shields.
struct StatusPill<Icon: View>: View {
    let value: Int
    let label: String
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(spacing: 8) {
            icon.frame(width: 34, height: 34)
            Text("\(value)")
                .font(Theme.font(24))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 7)
        .padding(.trailing, 18)
        .padding(.vertical, 5)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(Capsule().fill(Theme.ink).offset(y: 5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }
}

/// A Moti (pearl): the everyday currency.
struct MotiIcon: View {
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [.white, Color(hex: 0xE9E4F5)], center: .init(x: 0.35, y: 0.3), startRadius: 1, endRadius: 18))
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
            .padding(3)
    }
}

/// A Taara (star): earned for a good week.
struct TaaraIcon: View {
    var body: some View {
        Image(systemName: "star.fill")
            .font(.system(size: 24, weight: .black))
            .foregroundStyle(Theme.sunshine)
            .shadow(color: Theme.ink, radius: 0, x: 0, y: 0)
            .overlay(Image(systemName: "star").font(.system(size: 24, weight: .black)).foregroundStyle(Theme.ink))
    }
}

// MARK: - Round rail button with a need ring (.rbtn / .rcircle / .ring)

/// A big round button on the side rails. The optional ring shows how
/// looked-after a need is: full = happy, amber below 60%, red below 30%.
struct RingButton: View {
    let title: String
    let systemImage: String
    let fill: Color
    var level: Double? = nil
    var badge: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    if let level {
                        Circle()
                            .stroke(Theme.ink.opacity(0.15), lineWidth: 8)
                            .frame(width: 106, height: 106)
                        Circle()
                            .trim(from: 0, to: max(0.02, level))
                            .stroke(NeedLevel(level).color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 106, height: 106)
                            .animation(.easeInOut(duration: 0.6), value: level)
                    }
                    Circle()
                        .fill(fill)
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                        .background(Circle().fill(Theme.ink).offset(y: 6))
                        .frame(width: 84, height: 84)
                    Image(systemName: systemImage)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }
                .frame(width: 108, height: 108)
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text(badge)
                            .font(Theme.font(16))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .frame(minWidth: 32, minHeight: 32)
                            .background(Capsule().fill(Theme.alertRed))
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                            .offset(x: -2, y: 4)
                    }
                }
                Text(title)
                    .font(Theme.font(16, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Theme.ink))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        guard let level else { return title }
        return "\(title), \(Int(level * 100)) percent"
    }
}

// MARK: - Hint chip

/// One line of next-step help under the status bar.
struct HintChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Theme.font(17, .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.ink.opacity(0.85)))
    }
}

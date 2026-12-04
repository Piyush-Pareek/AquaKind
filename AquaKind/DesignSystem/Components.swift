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
    /// The tail on the right (for a fish on the right of the bubble).
    var tailOnRight = false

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
                BubbleShape(tailOnRight: tailOnRight)
                    .fill(.white)
                    .overlay(BubbleShape(tailOnRight: tailOnRight)
                        .stroke(Theme.ink, style: StrokeStyle(lineWidth: Theme.outline, lineJoin: .round)))
            )
            .accessibilityLabel(text)
    }
}

/// Rounded rectangle with a tail, drawn as one path so the outline has no seam.
nonisolated private struct BubbleShape: Shape {
    static let tailHeight: CGFloat = 18
    var tailOnRight = false

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - Self.tailHeight)
        let r = min(28, body.height / 2)
        let tailX = tailOnRight ? body.maxX - 64 : body.minX + 34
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

/// Glanceable counters in the top-right: stars and the streak.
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

/// A star: the game's only currency.
struct StarIcon: View {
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
    /// A smaller button (for things used less, like Food).
    var compact = false
    let action: () -> Void

    // The same size as the Play / Explore bubbles in the corners.
    private var ringSize: CGFloat { compact ? 70 : 94 }
    private var circleSize: CGFloat { compact ? 54 : 78 }

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 4 : 8) {
                ZStack {
                    if let level {
                        Circle()
                            .stroke(Theme.ink.opacity(0.15), lineWidth: compact ? 6 : 8)
                            .frame(width: ringSize, height: ringSize)
                            .offset(y: compact ? 2 : 3)
                        Circle()
                            .trim(from: 0, to: max(0.02, level))
                            .stroke(NeedLevel(level).color, style: StrokeStyle(lineWidth: compact ? 6 : 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: ringSize, height: ringSize)
                            .offset(y: compact ? 2 : 3)
                            .animation(.easeInOut(duration: 0.6), value: level)
                    }
                    // (The ring is centred on the whole button, face and its dark
                    // base underneath, so it sits evenly round it.)
                    Circle()
                        .fill(fill)
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                        .background(Circle().fill(Theme.ink).offset(y: compact ? 4 : 6))
                        .frame(width: circleSize, height: circleSize)
                    Image(systemName: systemImage)
                        .font(.system(size: compact ? 22 : 30, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }
                .frame(width: ringSize + 2, height: ringSize + 2)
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
                    .font(Theme.font(compact ? 13 : 16, .bold))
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
/// An instruction at the top of the screen. Big, bright yellow with a white
/// rim and a 💡, so it gets read: the small dark chip it used to be was
/// easy to miss, and children didn't know what to do.
struct HintChip: View {
    let text: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("💡").font(.system(size: 24))
            Text(text)
                .font(Theme.font(22, .heavy))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .frame(maxWidth: 760)
        // Rounded, not a capsule: a long hint can wrap onto two lines.
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.sunshine))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white, lineWidth: 3))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
        .accessibilityElement(children: .combine)
    }
}

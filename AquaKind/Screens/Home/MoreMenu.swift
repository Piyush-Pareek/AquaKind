import SwiftUI

/// One thing behind "More".
struct MoreItem: Identifiable {
    let symbol: String
    let title: String
    let action: () -> Void
    var id: String { title }
}

/// A big bubble in a bottom corner. Tap it and its places float out in a
/// quarter circle (up and in towards the middle), one after another.
struct CornerFan: View {
    enum Corner { case left, right }

    let corner: Corner
    let symbol: String
    let title: String
    let tint: Color
    let items: [MoreItem]
    @Binding var open: Bool

    var body: some View {
        ZStack(alignment: corner == .left ? .bottomLeading : .bottomTrailing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let n = max(1, items.count - 1)
                // From straight up (90°) round to the side (10°), towards the middle of the screen.
                let angle = (90 - 80 * Double(index) / Double(n)) * .pi / 180
                let radius: CGFloat = 190
                let dx = CGFloat(cos(angle)) * radius * (corner == .left ? 1 : -1)
                bubble(item)
                    .offset(x: open ? dx : 0, y: open ? -CGFloat(sin(angle)) * radius : 0)
                    .scaleEffect(open ? 1 : 0.2)
                    .opacity(open ? 1 : 0)
                    .animation(.spring(duration: 0.45, bounce: 0.35).delay(open ? Double(index) * 0.04 : 0), value: open)
            }
            Button {
                withAnimation(.spring(duration: 0.35)) { open.toggle() }
                SoundPlayer.shared.play(.bubble, volume: 0.5)
            } label: {
                VStack(spacing: 2) {
                    // Same size as the buttons down the sides (78 in a 96 frame).
                    Image(systemName: open ? "xmark" : symbol)
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 78, height: 78)
                        .background(Circle().fill(tint))
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                        .overlay(Circle().trim(from: 0.55, to: 0.8).stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 5, lineCap: .round)).padding(10))
                        .background(Circle().fill(Theme.ink).offset(y: 6))
                        .frame(width: 96, height: 96)
                    Text(title).font(Theme.font(16, .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 1)
                        .background(Capsule().fill(Theme.ink))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(open ? "Close \(title)" : title)
        }
    }

    private func bubble(_ item: MoreItem) -> some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { open = false }
            item.action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: item.symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.ink.opacity(1))
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(tint.mix(with: .white, by: 0.45)))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                    .overlay(Circle().trim(from: 0.55, to: 0.75).stroke(.white.opacity(0.8), style: StrokeStyle(lineWidth: 4, lineCap: .round)).padding(8))
                Text(item.title)
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 1)
                    .background(Capsule().fill(Theme.ink))
                    .fixedSize()
            }
            .frame(width: 80)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(open)
        .accessibilityLabel(item.title)
    }
}

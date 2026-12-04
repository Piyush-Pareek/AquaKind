import SwiftUI

/// The last step for a decoration (or a plant the child drew): back, middle
/// or front of the tank? A little tank shows where it will stand.
struct PlaceItemView<Preview: View>: View {
    var title: String
    var suggested: TankRow
    @ViewBuilder var preview: () -> Preview
    var onBack: () -> Void
    var onPlace: (TankRow) -> Void

    @State private var row: TankRow?

    private var chosen: TankRow { row ?? suggested }

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                StudioTopBar(title: title, step: "2 Place", onBack: onBack)
                HStack(alignment: .top, spacing: 28) {
                    miniTank
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(TankRow.allCases) { r in rowCard(r) }
                        Spacer(minLength: 0)
                        HStack {
                            Spacer()
                            Button { onPlace(chosen) } label: {
                                Label("Put it in my tank!", systemImage: "sparkles")
                            }
                            .buttonStyle(.chunky)
                        }
                    }
                    .frame(width: 360)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
        .animation(.spring(duration: 0.35), value: chosen)
    }

    /// Water, sand with three rows, and the thing standing in the chosen row.
    private var miniTank: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let sandTop = h * 0.62
            let rowY: [TankRow: CGFloat] = [.back: sandTop + h * 0.06, .middle: sandTop + h * 0.18, .front: sandTop + h * 0.31]
            let rowScale: [TankRow: CGFloat] = [.back: 0.75, .middle: 0.9, .front: 1.05]
            ZStack {
                LinearGradient(colors: [Theme.waterTop, Theme.waterDeep], startPoint: .top, endPoint: .bottom)
                Rectangle().fill(Theme.sand)
                    .frame(height: h - sandTop)
                    .position(x: w / 2, y: sandTop + (h - sandTop) / 2)
                ForEach(TankRow.allCases) { r in
                    Capsule()
                        .fill(r == chosen ? Theme.sunshine.opacity(0.7) : .white.opacity(0.25))
                        .frame(width: w * 0.86, height: 14)
                        .position(x: w / 2, y: rowY[r] ?? sandTop)
                }
                preview()
                    .scaleEffect(rowScale[chosen] ?? 1, anchor: .bottom)
                    .frame(maxWidth: w * 0.6, maxHeight: h * 0.55, alignment: .bottom)
                    .position(x: w / 2, y: (rowY[chosen] ?? sandTop) - h * 0.55 / 2)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.outline))
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.ink).offset(y: 8))
        .accessibilityHidden(true)
    }

    private func rowCard(_ r: TankRow) -> some View {
        let selected = r == chosen
        return Button { row = r } label: {
            HStack(spacing: 14) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(selected ? Theme.leafDark : Theme.ink.opacity(0.4))
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.title).font(Theme.font(22))
                    Text(r == suggested ? "\(r.blurb) · looks best here" : r.blurb)
                        .font(Theme.font(14, .bold))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .frame(height: 86)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(selected ? Theme.sunshine.opacity(0.5) : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(selected ? Theme.ink : Theme.ink.opacity(0.25), lineWidth: selected ? 4 : 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(r.title) of the tank. \(r.blurb)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

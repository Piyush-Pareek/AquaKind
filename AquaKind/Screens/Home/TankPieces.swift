import SwiftUI

/// The rock the child picked when building the tank, drawn exactly as on
/// the build screen, sitting on the sand in the middle of the tank.
struct StarterRockLayer: View {
    let rock: StarterRock
    let size: CGSize
    /// The child's sand hills (home tank), so the rock sits right on the sand.
    var sandShape: [Double]? = nil
    /// Where the sand starts in a plain window (share of the height), if not the home tank.
    var sandTop: CGFloat? = nil

    /// The sand's surface under the rock (design units, 834 high).
    private var sandY: CGFloat {
        if let sandShape, sandShape.count >= 2 {
            let f = 640.0 / 1194 * Double(sandShape.count - 1)
            let i = min(sandShape.count - 2, Int(f))
            let h = sandShape[i] + (sandShape[i + 1] - sandShape[i]) * (f - Double(i))
            return 668 - CGFloat(h) * 300
        }
        return 656
    }

    var body: some View {
        let s = size.designScale
        let h = 100 * s
        // Its bottom sinks a little into the sand: never a gap underneath.
        let bottom = sandTop.map { size.height * $0 + h * 0.12 } ?? size.fromDesign(640, sandY).y + h * 0.18
        RockArt(kind: rock)
            .frame(width: 230 * s, height: h)
            .position(x: size.fromDesign(640, 0).x, y: bottom - h / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// While feeding, the tank shrinks a little so you see the whole aquarium:
/// this draws its lid, glass edges and shine round it.
struct FeedingAquariumFrame: View {
    let size: CGSize

    var body: some View {
        // Same rectangle as the tank scaled to 0.8 from the bottom.
        let rect = CGRect(x: size.width * 0.1, y: size.height * 0.2, width: size.width * 0.8, height: size.height * 0.8)
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Theme.ink, lineWidth: 8)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
            Rectangle().fill(Theme.ink)
                .frame(width: rect.width, height: 14)
                .position(x: rect.midX, y: rect.minY + 7)
            AquariumLid(width: rect.width + 24)
                .position(x: rect.midX, y: rect.minY - 10)
            GlassFront()
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// Soft shine on the front glass (it's over the fish, like real glass).
struct GlassFront: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            Path { p in
                p.move(to: CGPoint(x: w * 0.06, y: 0))
                p.addLine(to: CGPoint(x: w * 0.13, y: 0))
                p.addLine(to: CGPoint(x: w * 0.03, y: h))
                p.addLine(to: CGPoint(x: -w * 0.04, y: h))
                p.closeSubpath()
                p.move(to: CGPoint(x: w * 0.16, y: 0))
                p.addLine(to: CGPoint(x: w * 0.18, y: 0))
                p.addLine(to: CGPoint(x: w * 0.08, y: h))
                p.addLine(to: CGPoint(x: w * 0.06, y: h))
                p.closeSubpath()
            }
            .fill(.white.opacity(0.1))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

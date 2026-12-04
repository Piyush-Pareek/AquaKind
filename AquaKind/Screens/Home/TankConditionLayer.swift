import SwiftUI

/// What Aqua Care fixes, shown on the real tank so the child sees why it
/// matters: fingerprints on the glass, dirt on the sand, cloudy water and
/// (on Tank Day) green algae creeping in from the corners. Each one goes
/// away when its Aqua Care job is done.
struct TankConditionLayer: View {
    /// Smudges on the glass (0 = clean).
    var smudges: Int
    /// Bits of dirt on the sand (0 = clean).
    var dirt: Int
    /// 0 clear … 1 very cloudy.
    var cloudy: Double
    var algae: Bool

    var body: some View {
        // Tiled: a long aquarium is wider than one Canvas may be.
        TiledCanvas { context, size in
            let w = size.width, h = size.height

            // Cloudy water: a milky, yellow-green haze.
            if cloudy > 0.05 {
                context.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .color(Color(hex: 0xB8A970).opacity(cloudy * 0.32)))
                context.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .color(.white.opacity(cloudy * 0.12)))
            }

            // Dirt on the sand.
            for k in 0..<(dirt * 4) {
                let x = w * (0.04 + CGFloat((k * 37) % 92) / 100)
                let y = h * (0.84 + CGFloat((k * 23) % 12) / 100)
                let r: CGFloat = 4 + CGFloat(k % 3) * 2
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.7, width: r * 2, height: r * 1.4)),
                             with: .color(Color(hex: 0x6B4E2E).opacity(0.7)))
            }

            // Algae: soft green fuzz from the corners and edges.
            if algae {
                let patches: [(CGFloat, CGFloat, CGFloat)] = [
                    (0.0, 0.08, 0.16), (0.02, 0.55, 0.12), (1.0, 0.12, 0.15), (0.98, 0.62, 0.13),
                    (0.35, 0.0, 0.1), (0.7, 0.02, 0.09), (0.18, 0.78, 0.08), (0.84, 0.8, 0.09),
                ]
                for (px, py, pr) in patches {
                    let c = CGPoint(x: px * w, y: py * h)
                    let r = pr * min(w, h) * 1.4
                    context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                                 with: .radialGradient(Gradient(colors: [Color(hex: 0x4E8F3A).opacity(0.6), Color(hex: 0x6DB35A).opacity(0.25), .clear]),
                                                       center: c, startRadius: 0, endRadius: r))
                }
            }

            // Fingerprints on the glass: soft smears with little whorls.
            for k in 0..<smudges {
                let cx = w * (0.1 + CGFloat((k * 41 + 13) % 80) / 100)
                let cy = h * (0.18 + CGFloat((k * 29 + 7) % 55) / 100)
                let rx: CGFloat = 34 + CGFloat(k % 3) * 10, ry: CGFloat = 44 + CGFloat(k % 2) * 10
                let angle = Double(k) * 0.7
                var smear = context
                smear.translateBy(x: cx, y: cy)
                smear.rotate(by: .radians(angle))
                smear.fill(Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)),
                           with: .radialGradient(Gradient(colors: [.white.opacity(0.32), .white.opacity(0.12), .clear]),
                                                 center: .zero, startRadius: 0, endRadius: ry))
                for ring in 1...4 {
                    let f = CGFloat(ring) / 5
                    smear.stroke(Path(ellipseIn: CGRect(x: -rx * f, y: -ry * f, width: rx * 2 * f, height: ry * 2 * f)),
                                 with: .color(.white.opacity(0.18)), lineWidth: 2)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

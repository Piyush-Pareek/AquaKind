import SwiftUI

// What each chapter leaves in the child's real tank, so the story and the
// aquarium go together:
//   Ch 3 Fish Castle · Ch 4 Coral Arch · Ch 5 Bubble Stone · Ch 6 Treasure Chest
//   Ch 7 Diya Lantern + the glowing night garden · Ch 8 Starfish + festival flags

extension GameRules {
    /// The free decoration a chapter puts in the tank (nil = none).
    /// If the child already has it, the second choice is used.
    static func chapterGift(_ chapter: Int) -> [DecorKind] {
        switch chapter {
        case 3: [.littleCastle]
        case 4: [.coralArch, .shellBed]
        case 5: [.bubbler]
        case 6: [.treasureChest]
        case 7: [.diya]
        case 8: [.starfish, .anchor]
        default: []
        }
    }
}

/// Tiny lights drifting through the night garden (Chapter 7 onwards, at night).
struct NightGlowLayer: View {
    var time: Double

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                for i in 0..<26 {
                    let seed = Double(i) * 12.9898
                    let baseX = (sin(seed) * 0.5 + 0.5) * size.width
                    let baseY = size.height * (0.35 + (cos(seed * 1.7) * 0.5 + 0.5) * 0.55)
                    let x = baseX + sin(time * 0.4 + seed) * 30
                    let y = baseY + cos(time * 0.3 + seed) * 18
                    let pulse = 0.5 + 0.5 * sin(time * 2 + seed)
                    let r = 4 + pulse * 4
                    let colour = i % 3 == 0 ? Color(hex: 0x9CF6FF) : i % 3 == 1 ? Color(hex: 0xFFE27A) : Color(hex: 0xC9B8FF)
                    context.fill(Path(ellipseIn: CGRect(x: x - r * 3, y: y - r * 3, width: r * 6, height: r * 6)),
                                 with: .color(colour.opacity(0.18 * pulse)))
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(colour.opacity(0.9)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Festival flags across the top of the tank (Chapter 8: the 100 Good Days party).
struct FestivalBunting: View {
    var time: Double

    private let colours: [Color] = [Theme.coral, Theme.sunshine, Theme.mint, Theme.sky, Theme.pink, Theme.violet]

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                let sag: CGFloat = 46
                let count = 16
                func y(at x: CGFloat) -> CGFloat {
                    let p = x / size.width
                    return 8 + sag * 4 * p * (1 - p)
                }
                var string = Path()
                string.move(to: CGPoint(x: 0, y: y(at: 0)))
                for i in 1...40 {
                    let x = size.width * CGFloat(i) / 40
                    string.addLine(to: CGPoint(x: x, y: y(at: x)))
                }
                context.stroke(string, with: .color(Theme.ink), lineWidth: 3)
                for i in 0..<count {
                    let x = size.width * (CGFloat(i) + 0.5) / CGFloat(count)
                    let top = y(at: x)
                    let swing = sin(time * 2 + Double(i)) * 4
                    var flag = Path()
                    flag.move(to: CGPoint(x: x - 18, y: top))
                    flag.addLine(to: CGPoint(x: x + 18, y: top))
                    flag.addLine(to: CGPoint(x: x + swing, y: top + 40))
                    flag.closeSubpath()
                    context.fill(flag, with: .color(colours[i % colours.count]))
                    context.stroke(flag, with: .color(Theme.ink), lineWidth: 2.5)
                }
            }
            .frame(width: geo.size.width, height: 110)
        }
        .frame(height: 110)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

import SwiftUI

/// A hand that acts out the next thing to do, over any screen. Points are
/// spots inside views marked with `.guideTarget(name)` (0…1 of their size).
enum HandHint: Equatable {
    /// Tap the middle of a target.
    case tap(String)
    /// Pick something up in one target and slide it into another.
    case drag(String, UnitPoint, String, UnitPoint)
    /// Rub back and forth inside a target.
    case swipe(String, UnitPoint, UnitPoint)

    func motion(in targets: [String: CGRect]) -> GestureHand.Motion? {
        func point(_ name: String, _ u: UnitPoint) -> CGPoint? {
            targets[name].map { CGPoint(x: $0.minX + $0.width * u.x, y: $0.minY + $0.height * u.y) }
        }
        switch self {
        case .tap(let name):
            return point(name, .center).map { .tap($0) }
        case .drag(let a, let ua, let b, let ub):
            guard let from = point(a, ua), let to = point(b, ub) else { return nil }
            return .drag(from: from, to: to)
        case .swipe(let name, let ua, let ub):
            guard let from = point(name, ua), let to = point(name, ub) else { return nil }
            return .swipe(from: from, to: to)
        }
    }
}

extension View {
    /// Shows a hand acting out `hint` (nil shows nothing). Never takes touches.
    func handHint(_ hint: HandHint?) -> some View {
        overlayPreferenceValue(GuideTargetKey.self) { anchors in
            // Not while the guide is giving tips: one instruction at a time.
            if let hint, !GuideStage.shared.isGuiding {
                GeometryReader { proxy in
                    let targets = anchors.mapValues { proxy[$0] }
                    TimelineView(.animation) { timeline in
                        if let motion = hint.motion(in: targets) {
                            GestureHand(motion: motion, time: timeline.date.timeIntervalSinceReferenceDate, size: 56)
                        }
                    }
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
    }
}

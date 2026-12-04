import PencilKit
import SwiftUI

/// Measures how much of Bubbles' dotted outline the child has traced, and
/// "snaps" their tracing into the clean outline once they're done.
/// All points here are in the fish's drawing box (0…270 × 0…230), the same
/// space the PencilKit drawing is stored in.
enum OutlineTracing {
    /// Trace this much of the outline to earn the proper outline.
    static let goal = 0.75
    /// How close (in drawing units) a stroke must pass to count as tracing.
    static let reach: CGFloat = 9

    /// Evenly spread points along the visible outline: tail, fins, body,
    /// side fin. Lines hidden inside the body (fin bases, tail tip) are skipped.
    static let samples: [CGPoint] = {
        let body = BubblesFishView.body
        let origin = BubblesFishView.box.origin
        var points: [CGPoint] = []
        for path in [BubblesFishView.tail, BubblesFishView.topFin, BubblesFishView.bottomFin] {
            points += sample(path).filter { !body.contains($0) }
        }
        points += sample(body)
        points += sample(BubblesFishView.sideFin)
        return points.map { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }
    }()

    /// Fraction of the outline (0…1) that has a stroke passing near it.
    static func tracedFraction(of drawing: PKDrawing) -> Double {
        let grid = PointGrid(points: strokePoints(of: drawing), cell: reach)
        guard !grid.isEmpty else { return 0 }
        let covered = samples.filter { grid.hasPoint(near: $0, within: reach) }.count
        return Double(covered) / Double(samples.count)
    }

    /// The drawing without the strokes that were tracing the outline, so the
    /// clean outline can take their place. Colouring strokes are kept.
    static func removingTracingStrokes(from drawing: PKDrawing) -> PKDrawing {
        PKDrawing(strokes: drawing.strokes.filter { !isTracing($0) })
    }

    /// Only the strokes that trace the outline: the child's own outline,
    /// kept when "Start again" washes the colours away.
    static func tracingStrokes(in drawing: PKDrawing) -> PKDrawing {
        PKDrawing(strokes: drawing.strokes.filter { isTracing($0) })
    }

    /// A stroke that mostly runs along the outline.
    private static func isTracing(_ stroke: PKStroke) -> Bool {
        let points = points(of: stroke)
        guard !points.isEmpty else { return false }
        let outline = PointGrid(points: samples, cell: reach)
        let near = points.filter { outline.hasPoint(near: $0, within: reach + 3) }.count
        return Double(near) / Double(points.count) >= 0.7
    }

    // MARK: Helpers

    private static func strokePoints(of drawing: PKDrawing) -> [CGPoint] {
        drawing.strokes.flatMap(points(of:))
    }

    private static func points(of stroke: PKStroke) -> [CGPoint] {
        stroke.path.interpolatedPoints(by: .distance(3)).map { $0.location.applying(stroke.transform) }
    }

    /// Points along a path, about every few units.
    static func sample(_ path: Path, steps: Int = 24) -> [CGPoint] {
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var start = CGPoint.zero
        func add(_ f: (CGFloat) -> CGPoint) {
            for i in 1...steps { points.append(f(CGFloat(i) / CGFloat(steps))) }
        }
        path.forEach { element in
            switch element {
            case .move(let p):
                current = p
                start = p
            case .line(let p):
                let a = current
                add { t in CGPoint(x: a.x + (p.x - a.x) * t, y: a.y + (p.y - a.y) * t) }
                current = p
            case .quadCurve(let p, let c):
                let a = current
                add { t in
                    let u = 1 - t
                    return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * p.x,
                                   y: u * u * a.y + 2 * u * t * c.y + t * t * p.y)
                }
                current = p
            case .curve(let p, let c1, let c2):
                let a = current
                add { t in
                    let u = 1 - t
                    return CGPoint(x: u * u * u * a.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * p.x,
                                   y: u * u * u * a.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * p.y)
                }
                current = p
            case .closeSubpath:
                if current != start {
                    let a = current, b = start
                    add { t in CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
                }
                current = start
            }
        }
        return points
    }
}

/// Buckets points into a grid so "is any point near here?" is fast.
private struct PointGrid {
    private var cells: [Int: [CGPoint]] = [:]
    private let size: CGFloat

    init(points: [CGPoint], cell: CGFloat) {
        size = cell
        for p in points { cells[key(Int((p.x / size).rounded(.down)), Int((p.y / size).rounded(.down))), default: []].append(p) }
    }

    var isEmpty: Bool { cells.isEmpty }

    func hasPoint(near p: CGPoint, within r: CGFloat) -> Bool {
        let cx = Int((p.x / size).rounded(.down)), cy = Int((p.y / size).rounded(.down))
        let span = Int((r / size).rounded(.up))
        for dx in -span...span {
            for dy in -span...span {
                for q in cells[key(cx + dx, cy + dy)] ?? [] where hypot(q.x - p.x, q.y - p.y) <= r {
                    return true
                }
            }
        }
        return false
    }

    private func key(_ x: Int, _ y: Int) -> Int { x &* 73_856_093 ^ y &* 19_349_663 }
}

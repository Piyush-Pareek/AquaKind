import Foundation
import simd

/// What the child said they're making. It only sets defaults (how puffy,
/// how it moves); it never rejects a drawing.
nonisolated enum CreationKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case creature, plant, decoration

    var id: String { rawValue }

    var title: String {
        switch self {
        case .creature: "Sea Creature"
        case .plant: "Water Plant"
        case .decoration: "Tank Decoration"
        }
    }

    var emoji: String {
        switch self {
        case .creature: "🐠"
        case .plant: "🌿"
        case .decoration: "🏰"
        }
    }

    /// Soft style only: how deep it gets in the middle, compared with its
    /// half-width (1 would make a round shape a full ball).
    var puff: Float {
        switch self {
        case .creature: 0.55
        case .plant: 0.12
        case .decoration: 0.75
        }
    }

    /// Toy style: half the thickness of the flat part (the longer side is 1).
    var slab: Float {
        switch self {
        case .creature: 0.05
        case .plant: 0.018
        case .decoration: 0.08
        }
    }

    /// Toy style: a gentle extra rise in the middle (0 keeps the front flat).
    var dome: Float {
        switch self {
        case .creature: 0.03
        case .plant: 0
        case .decoration: 0.015
        }
    }
}

/// How the drawing becomes 3D.
nonisolated enum CreationStyle: String, CaseIterable, Sendable, Identifiable {
    /// Like a chunky painted wooden or clay toy: the front stays (almost) flat,
    /// so the drawing looks exactly as drawn, with a round edge all round.
    case toy
    /// Monster Mash-style puffing: round like a plushie or balloon.
    case soft

    var id: String { rawValue }
    var title: String { self == .toy ? "Toy" : "Soft" }
}

/// A finished 3D shape, ready for RealityKit (no RealityKit types here).
/// World units: the longer side of the cropped drawing is 1.
nonisolated struct GeometryData: Sendable {
    var positions: [SIMD3<Float>]
    var normals: [SIMD3<Float>]
    /// The drawing's own coordinates, so the child's colours land exactly where they drew them.
    var uvs: [SIMD2<Float>]
    var indices: [UInt32]
    /// Per vertex: 0 at the nose (+x side) … 1 at the tail. Drives the swim wave.
    var spine: [Float]
    var boundsMin: SIMD3<Float>
    var boundsMax: SIMD3<Float>

    var size: SIMD3<Float> { boundsMax - boundsMin }
    var triangleCount: Int { indices.count / 3 }
}

nonisolated struct InflationSettings: Sendable {
    var style: CreationStyle
    /// Soft style: see `CreationKind.puff`.
    var puff: Float
    /// Toy style: half-thickness of the flat part, and the extra middle rise
    /// (world units, the longer side is 1).
    var slab: Float
    var dome: Float
    /// Toy style: how far in from the edge the rounding reaches, as a share of
    /// `slab` (1 = a quarter-circle edge).
    var bevel: Float = 1
    /// Grid cells along the longer side. More = keeps more of the drawing's detail.
    var gridCells = 150
    /// Mirror left-right, so the nose the child tapped ends up facing +x.
    var flipped = false

    init(kind: CreationKind, style: CreationStyle = .toy, flipped: Bool = false) {
        self.style = style
        puff = kind.puff
        slab = kind.slab
        dome = kind.dome
        self.flipped = flipped
    }
}

/// Turns a flat silhouette into 3D. Toy style (default) keeps the front flat
/// with a round edge, so the drawing looks exactly as drawn. Soft style is
/// plushie-like puffing (the idea behind Monster Mash): solve ∇²u = −1 inside the shape with u = 0 on the
/// edge, then puff each point out by √u. The square root makes the front and
/// back meet in a round rim instead of a sharp seam, and thin parts (fins,
/// teeth) stay thin while fat parts (bodies) get round.
///
/// Done on a smoothed grid with marching squares for the edge, which gives a
/// smooth outline without a full constrained Delaunay triangulation.
nonisolated enum InflationMesher {

    static func build(from mask: ShapeMask, settings: InflationSettings) -> GeometryData? {
        let w = mask.width, h = mask.height
        guard w > 2, h > 2 else { return nil }
        let longest = max(w, h)
        let step = Float(longest) / Float(max(8, settings.gridCells))   // mask pixels per cell
        let gw = Int((Float(w) / step).rounded(.up)) + 1                 // grid points across
        let gh = Int((Float(h) / step).rounded(.up)) + 1
        let field = smoothField(mask, gw: gw, gh: gh, step: step)
        let inside = field.map { $0 >= 0.5 }
        guard inside.contains(true) else { return nil }
        let u = solvePoisson(inside: inside, gw: gw, gh: gh)

        let unit = 1 / Float(longest)
        let depth: [Float]
        switch settings.style {
        case .soft:
            // A disc of radius R gets √u = R/2 in the middle, so
            // `puff * 2 * √u` makes its depth `puff × R`.
            depth = u.map { settings.puff * 2 * $0.squareRoot() * step * unit }
        case .toy:
            // Flat front and back with a round edge: depth follows a quarter
            // circle over the first `bevel` of distance from the edge, then
            // stays level, plus a gentle dome. Thin parts (fins, leaves,
            // teeth) just get thinner, never lumpy.
            let dist = distanceToEdge(inside: inside, field: field, gw: gw, gh: gh)
            let maxRoot = max(1e-6, u.max().map { $0.squareRoot() } ?? 1)
            let bevel = max(1e-4, settings.slab * settings.bevel)
            depth = zip(dist, u).map { d, ui in
                let edge = min(1, d * step * unit / bevel)
                let round = (1 - (1 - edge) * (1 - edge)).squareRoot()
                return settings.slab * round + settings.dome * ui.squareRoot() / maxRoot * round
            }
        }

        var builder = MeshAccumulator(gw: gw, gh: gh)

        func world(_ px: Float, _ py: Float) -> SIMD2<Float> {
            let x = (px - Float(w) / 2) * unit
            return [settings.flipped ? -x : x, (Float(h) / 2 - py) * unit]
        }
        func uv(_ px: Float, _ py: Float) -> SIMD2<Float> { [px / Float(w), 1 - py / Float(h)] }

        func corner(_ gx: Int, _ gy: Int, back: Bool) -> UInt32 {
            let i = gy * gw + gx
            if let v = builder.corner(i, back: back) { return v }
            let px = Float(gx) * step, py = Float(gy) * step
            let xy = world(px, py)
            return builder.addCorner(i, back: back, position: [xy.x, xy.y, back ? -depth[i] : depth[i]], uv: uv(px, py))
        }

        /// The point on a cell edge where the smoothed outline crosses (depth 0, shared by front and back).
        func edge(_ a: (Int, Int), _ b: (Int, Int)) -> UInt32 {
            let horizontal = a.1 == b.1
            let key = horizontal ? a.1 * (gw - 1) + min(a.0, b.0) : min(a.1, b.1) * gw + a.0
            if let v = builder.edge(key, horizontal: horizontal) { return v }
            let (pin, pout) = inside[a.1 * gw + a.0] ? (a, b) : (b, a)
            let fin = field[pin.1 * gw + pin.0], fout = field[pout.1 * gw + pout.0]
            let t = min(0.98, max(0.02, (0.5 - fin) / (fout - fin)))
            let px = (Float(pin.0) + t * Float(pout.0 - pin.0)) * step
            let py = (Float(pin.1) + t * Float(pout.1 - pin.1)) * step
            let xy = world(px, py)
            return builder.addEdge(key, horizontal: horizontal, position: [xy.x, xy.y, 0], uv: uv(px, py))
        }

        enum Ref { case corner(Int, Int), edge((Int, Int), (Int, Int)) }

        func emit(_ polygon: [Ref]) {
            guard polygon.count >= 3 else { return }
            for back in [false, true] {
                let ids = polygon.map { ref -> UInt32 in
                    switch ref {
                    case .corner(let x, let y): corner(x, y, back: back)
                    case .edge(let a, let b): edge(a, b)
                    }
                }
                for k in 1..<(ids.count - 1) {
                    builder.addTriangle(ids[0], ids[k], ids[k + 1], facingFront: !back)
                }
            }
        }

        for gy in 0..<(gh - 1) {
            for gx in 0..<(gw - 1) {
                let cs = [(gx, gy), (gx + 1, gy), (gx + 1, gy + 1), (gx, gy + 1)]
                let ins = cs.map { inside[$0.1 * gw + $0.0] }
                let n = ins.filter { $0 }.count
                if n == 0 { continue }

                let saddle = n == 2 && ins[0] == ins[2]
                if saddle {
                    let centre = cs.map { field[$0.1 * gw + $0.0] }.reduce(0, +) / 4
                    if centre < 0.5 {
                        // Two separate corners: one small triangle each.
                        for k in 0..<4 where ins[k] {
                            emit([.corner(cs[k].0, cs[k].1), .edge(cs[k], cs[(k + 1) % 4]), .edge(cs[(k + 3) % 4], cs[k])])
                        }
                        continue
                    }
                }
                // Walk round the cell: inside corners, plus the crossing on every edge that changes.
                var polygon: [Ref] = []
                for k in 0..<4 {
                    let next = (k + 1) % 4
                    if ins[k] { polygon.append(.corner(cs[k].0, cs[k].1)) }
                    if ins[k] != ins[next] { polygon.append(.edge(cs[k], cs[next])) }
                }
                emit(polygon)
            }
        }

        return builder.finish()
    }

    // MARK: Field and Poisson

    /// How "inside" each grid point is (0…1), blurred so the outline is smooth, not pixel steps.
    static func smoothField(_ mask: ShapeMask, gw: Int, gh: Int, step: Float) -> [Float] {
        let w = mask.width, h = mask.height
        // Summed-area table: any box average in four lookups.
        var sat = [Int32](repeating: 0, count: (w + 1) * (h + 1))
        for y in 0..<h {
            var row: Int32 = 0
            for x in 0..<w {
                row += mask.bits[y * w + x] ? 1 : 0
                sat[(y + 1) * (w + 1) + x + 1] = sat[y * (w + 1) + x + 1] + row
            }
        }
        let r = max(1, Int((step * 0.5).rounded()))
        let area = Float((2 * r + 1) * (2 * r + 1))
        var field = [Float](repeating: 0, count: gw * gh)
        for gy in 0..<gh {
            for gx in 0..<gw {
                let cx = Int(Float(gx) * step), cy = Int(Float(gy) * step)
                let x0 = min(w, max(0, cx - r)), x1 = min(w, max(0, cx + r + 1))
                let y0 = min(h, max(0, cy - r)), y1 = min(h, max(0, cy + r + 1))
                let sum = sat[y1 * (w + 1) + x1] - sat[y0 * (w + 1) + x1] - sat[y1 * (w + 1) + x0] + sat[y0 * (w + 1) + x0]
                field[gy * gw + gx] = Float(sum) / area
            }
        }
        // No extra blur (it rounds off spikes, fins and teeth). Just make sure
        // the border is outside so the mesh always closes.
        for gx in 0..<gw { field[gx] = 0; field[(gh - 1) * gw + gx] = 0 }
        for gy in 0..<gh { field[gy * gw] = 0; field[gy * gw + gw - 1] = 0 }
        return field
    }

    /// Distance (in grid cells) from each inside point to the outline, using
    /// the same sub-cell edge crossings as the mesh, spread with a two-pass
    /// chamfer. Outside points are 0.
    static func distanceToEdge(inside: [Bool], field: [Float], gw: Int, gh: Int) -> [Float] {
        let far = Float(gw + gh)
        var d = [Float](repeating: 0, count: gw * gh)
        for gy in 0..<gh {
            for gx in 0..<gw {
                let i = gy * gw + gx
                guard inside[i] else { continue }
                var best = far
                for (nx, ny) in [(gx - 1, gy), (gx + 1, gy), (gx, gy - 1), (gx, gy + 1)]
                where nx >= 0 && ny >= 0 && nx < gw && ny < gh && !inside[ny * gw + nx] {
                    let fout = field[ny * gw + nx]
                    best = min(best, (field[i] - 0.5) / max(1e-6, field[i] - fout))
                }
                d[i] = best
            }
        }
        let diagonal: Float = 1.41421356
        func relax(_ i: Int, _ j: Int, _ cost: Float) {
            if inside[i] { d[i] = min(d[i], d[j] + cost) }
        }
        for gy in 1..<(gh - 1) {
            for gx in 1..<(gw - 1) {
                let i = gy * gw + gx
                relax(i, i - 1, 1); relax(i, i - gw, 1)
                relax(i, i - gw - 1, diagonal); relax(i, i - gw + 1, diagonal)
            }
        }
        for gy in stride(from: gh - 2, through: 1, by: -1) {
            for gx in stride(from: gw - 2, through: 1, by: -1) {
                let i = gy * gw + gx
                relax(i, i + 1, 1); relax(i, i + gw, 1)
                relax(i, i + gw + 1, diagonal); relax(i, i + gw - 1, diagonal)
            }
        }
        return d
    }

    /// ∇²u = −1 inside, u = 0 outside, by Gauss–Seidel with over-relaxation
    /// (a few milliseconds on an 80-cell grid).
    static func solvePoisson(inside: [Bool], gw: Int, gh: Int, iterations: Int = 220) -> [Float] {
        var u = [Float](repeating: 0, count: gw * gh)
        let omega = 2 / (1 + Float.pi / Float(max(gw, gh)))
        for _ in 0..<iterations {
            for gy in 1..<(gh - 1) {
                for gx in 1..<(gw - 1) {
                    let i = gy * gw + gx
                    guard inside[i] else { continue }
                    let target = (u[i - 1] + u[i + 1] + u[i - gw] + u[i + gw] + 1) / 4
                    u[i] += omega * (target - u[i])
                }
            }
        }
        return u
    }
}

/// Collects vertices (shared where they should be) and triangles, then works out normals.
nonisolated private struct MeshAccumulator {
    private var positions: [SIMD3<Float>] = []
    private var uvs: [SIMD2<Float>] = []
    private var indices: [UInt32] = []
    private var front: [Int32]
    private var back: [Int32]
    private var hEdges: [Int32]
    private var vEdges: [Int32]

    init(gw: Int, gh: Int) {
        front = Array(repeating: -1, count: gw * gh)
        back = front
        hEdges = Array(repeating: -1, count: gh * (gw - 1))
        vEdges = Array(repeating: -1, count: (gh - 1) * gw)
    }

    func corner(_ i: Int, back isBack: Bool) -> UInt32? {
        let v = isBack ? back[i] : front[i]
        return v >= 0 ? UInt32(v) : nil
    }

    mutating func addCorner(_ i: Int, back isBack: Bool, position: SIMD3<Float>, uv: SIMD2<Float>) -> UInt32 {
        let v = add(position, uv)
        if isBack { back[i] = Int32(v) } else { front[i] = Int32(v) }
        return v
    }

    func edge(_ key: Int, horizontal: Bool) -> UInt32? {
        let v = horizontal ? hEdges[key] : vEdges[key]
        return v >= 0 ? UInt32(v) : nil
    }

    mutating func addEdge(_ key: Int, horizontal: Bool, position: SIMD3<Float>, uv: SIMD2<Float>) -> UInt32 {
        let v = add(position, uv)
        if horizontal { hEdges[key] = Int32(v) } else { vEdges[key] = Int32(v) }
        return v
    }

    private mutating func add(_ p: SIMD3<Float>, _ uv: SIMD2<Float>) -> UInt32 {
        positions.append(p)
        uvs.append(uv)
        return UInt32(positions.count - 1)
    }

    /// Adds a triangle wound so it faces +z (front) or −z (back). Slivers are skipped.
    mutating func addTriangle(_ a: UInt32, _ b: UInt32, _ c: UInt32, facingFront: Bool) {
        guard a != b, b != c, a != c else { return }
        let pa = positions[Int(a)], pb = positions[Int(b)], pc = positions[Int(c)]
        let cross = (pb.x - pa.x) * (pc.y - pa.y) - (pb.y - pa.y) * (pc.x - pa.x)
        guard abs(cross) > 1e-10 else { return }
        if (cross > 0) == facingFront {
            indices += [a, b, c]
        } else {
            indices += [a, c, b]
        }
    }

    func finish() -> GeometryData? {
        guard !indices.isEmpty else { return nil }
        // Area-weighted smooth normals. Rim vertices are shared by front and
        // back, so their normals point sideways: a soft, round edge.
        var normals = [SIMD3<Float>](repeating: .zero, count: positions.count)
        for t in stride(from: 0, to: indices.count, by: 3) {
            let a = Int(indices[t]), b = Int(indices[t + 1]), c = Int(indices[t + 2])
            let n = simd_cross(positions[b] - positions[a], positions[c] - positions[a])
            normals[a] += n; normals[b] += n; normals[c] += n
        }
        normals = normals.map { simd_length($0) > 1e-12 ? simd_normalize($0) : [0, 0, 1] }

        var lo = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var hi = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for p in positions { lo = simd_min(lo, p); hi = simd_max(hi, p) }
        let length = max(hi.x - lo.x, 1e-6)
        let spine = positions.map { (hi.x - $0.x) / length }

        return GeometryData(positions: positions, normals: normals, uvs: uvs, indices: indices,
                            spine: spine, boundsMin: lo, boundsMax: hi)
    }
}

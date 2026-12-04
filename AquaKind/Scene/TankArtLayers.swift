import SwiftUI
import UIKit

// What the child made in Aqua Art, in the home tank: decor outlines,
// freehand plants and decorations on the sand, and freehand fish swimming
// as their own pictures.

/// Decoded pictures, so a PNG isn't decoded again on every frame.
@MainActor
enum ArtImageCache {
    private static var images: [Data: Image] = [:]
    private static var cutouts: [Data: CreatureCutout] = [:]

    static func image(_ png: Data) -> Image? {
        if let hit = images[png] { return hit }
        guard let ui = UIImage(data: png) else { return nil }
        let image = Image(uiImage: ui)
        if images.count > 40 { images.removeAll() }
        images[png] = image
        return image
    }

    /// Width ÷ height of a saved picture.
    static func aspect(_ png: Data) -> CGFloat {
        if let hit = aspects[png] { return hit }
        guard let size = UIImage(data: png)?.size, size.height > 0 else { return 1 }
        if aspects.count > 60 { aspects.removeAll() }
        aspects[png] = size.width / size.height
        return size.width / size.height
    }
    private static var aspects: [Data: CGFloat] = [:]

    /// The swimming shape of a drawn fish (for its tail swish).
    static func cutout(_ png: Data) -> CreatureCutout? {
        if let hit = cutouts[png] { return hit }
        guard let made = CreatureCutout.load(png: png) else { return nil }
        if cutouts.count > 20 { cutouts.removeAll() }
        cutouts[png] = made
        return made
    }
}

extension CreatureCutout {
    /// The cut-out as a PNG, to save with the fish, plant or decoration.
    var pngData: Data? {
        image.makeCGImage().flatMap { UIImage(cgImage: $0).pngData() }
    }

    /// A saved cut-out back from its PNG.
    static func load(png: Data) -> CreatureCutout? {
        guard let cg = UIImage(data: png)?.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        var silhouette = ShapeMask(width: w, height: h)
        for y in 0..<h { for x in 0..<w where pixels[(y * w + x) * 4 + 3] > 127 { silhouette[x, y] = true } }
        var thickness = [Float](repeating: 0, count: w)
        for x in 0..<w {
            var top = -1, bottom = -1
            for y in 0..<h where silhouette[x, y] {
                if top < 0 { top = y }
                bottom = y
            }
            thickness[x] = top < 0 ? 0 : Float(bottom - top + 1) / Float(h)
        }
        return CreatureCutout(image: RGBAImage(width: w, height: h, pixels: pixels),
                              silhouette: silhouette, thickness: thickness)
    }
}

// MARK: - On the sand

/// Decor outlines and freehand plants and decorations, standing on the sand,
/// back row first. Plants sway from their base.
struct TankArtLayer: View {
    let art: [TankArt]
    let size: CGSize
    var time: Double = 0
    /// The thing being carried by the child's finger (it lifts and follows).
    var moving: TankItemID? = nil
    var moveOffset: CGSize = .zero
    var moveScale: CGFloat = 1

    /// Where a piece stands (the middle of its base, design space) and its size.
    static func placement(of item: TankArt) -> (x: CGFloat, y: CGFloat, scale: CGFloat) {
        guard let place = item.place else { return (CGFloat(item.x), item.row.baseY, 1) }
        return (CGFloat(place.x), CGFloat(place.y), CGFloat(place.scale))
    }

    var body: some View {
        ZStack {
            ForEach(art.filter(\.inTank).sorted { Self.placement(of: $0).y < Self.placement(of: $1).y }) { item in
                let placed = Self.placement(of: item)
                let lifted = moving == .art(item.id)
                TankArtPiece(item: item, height: item.height * size.designScale * placed.scale,
                             sway: item.sways ? sin((time + item.x / 97) * 2 * .pi / 4.5) * 3 : 0)
                    .scaleEffect(lifted ? moveScale : 1, anchor: .bottom)
                    .shadow(color: .black.opacity(lifted ? 0.35 : 0), radius: 12, y: 14)
                    .position(base(of: item))
                    .offset(lifted ? moveOffset : .zero)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Centre of the piece's frame, so its base sits on its spot.
    private func base(of item: TankArt) -> CGPoint {
        let placed = Self.placement(of: item)
        let foot = size.fromDesign(placed.x, placed.y)
        let h = item.height * size.designScale * placed.scale
        if item.outline != nil {
            // The outline's box reaches a little below its base.
            let k = h / DecorOutlineView.contentHeight
            return CGPoint(x: foot.x, y: foot.y + DecorOutlineView.box.midY * k)
        }
        return CGPoint(x: foot.x, y: foot.y - h / 2)
    }
}

/// One thing made in Aqua Art, `height` points tall.
struct TankArtPiece: View {
    let item: TankArt
    let height: CGFloat
    /// Degrees of sway around the base.
    var sway: Double = 0

    var body: some View {
        Group {
            if let outline = item.outline {
                let k = height / DecorOutlineView.contentHeight
                DecorOutlineView(outline: outline, paint: item.paint, scale: k, strokes: item.strokes)
            } else if let png = item.art, let image = ArtImageCache.image(png) {
                image
                    .resizable()
                    .interpolation(.high)
                    .frame(width: height * CGFloat(item.aspect), height: height)
                    .overlay {
                        if let face = item.face {
                            DrawnFaceView(face: face, size: CGSize(width: height * CGFloat(item.aspect), height: height), time: 0)
                        }
                    }
            }
        }
        .rotationEffect(.degrees(sway), anchor: .bottom)
        .shadow(color: .black.opacity(0.18), radius: 3, y: 4)
    }
}

extension DecorOutlineView {
    /// How tall the drawings really are inside the box (the flag reaches highest).
    static let contentHeight: CGFloat = 340
}

// MARK: - Swimming

/// Keeps every drawn fish's swim brain between frames.
@MainActor
final class DrawnSwimmers {
    private var brains: [Fish.ID: SwimBrain] = [:]
    let start = Date().timeIntervalSinceReferenceDate

    func clock(_ date: Date) -> Double { date.timeIntervalSinceReferenceDate - start }

    /// This frame's food (tank units, 0…1) and taps, from the tracker.
    private var food: [UUID: CGPoint] = [:]
    private(set) var eaten: Set<UUID> = []
    private var pendingTap: CGPoint?
    private var tapped: Set<Fish.ID> = []
    private var lastTapAt: Date?

    private weak var tracker: TankTracker?
    private var shownIDs: Set<Fish.ID> = []
    private var hidden: Set<Fish.ID> = []

    /// Reads what's going on in the tank (call once per frame, before `frame`).
    func sync(with tracker: TankTracker?, size: CGSize, fishes: [Fish.ID] = []) {
        guard let tracker, size.width > 0, size.height > 0 else { return }
        self.tracker = tracker
        // A drawn fish taken out of the tank: forget where it was (taps can't find a ghost).
        for gone in shownIDs.subtracting(fishes) {
            tracker.positions[gone] = nil
            tracker.radius[gone] = nil
        }
        shownIDs = Set(fishes)
        // What the fish ate last frame goes away in the food layer.
        tracker.eatenFood.formUnion(eaten)
        eaten.removeAll()
        food = tracker.food
            .filter { !tracker.eatenFood.contains($0.key) }
            .mapValues { CGPoint(x: $0.x / size.width, y: $0.y / size.height) }
        if let tap = tracker.lastTap, tap.at != lastTapAt, Date.now.timeIntervalSince(tap.at) < 0.5 {
            lastTapAt = tap.at
            pendingTap = CGPoint(x: tap.point.x / size.width, y: tap.point.y / size.height)
            tapped = []
        } else if pendingTap != nil, lastTapAt.map({ Date.now.timeIntervalSince($0) > 0.3 }) ?? true {
            pendingTap = nil
        }
    }

    func isHidden(_ id: Fish.ID) -> Bool { hidden.contains(id) }

    /// Tells the tank where a drawn fish is (so tapping it works like any fish).
    func report(_ id: Fish.ID, at point: CGPoint, radius: CGFloat) {
        tracker?.positions[id] = point
        tracker?.radius[id] = radius
    }

    /// A trick in 2D: how much to turn, squash (a spin) and hop. Wobbly while learning.
    func trickPose(for id: Fish.ID, fishHeight: CGFloat) -> (angle: Double, spin: CGFloat, hop: CGFloat) {
        guard let trick = tracker?.drawnTricks[id] else { return (0, 1, 0) }
        let duration = 0.9 + Double(100 - trick.skill) / 100 * 0.9
        let p = Date.now.timeIntervalSince(trick.at) / duration
        guard p < 1 else {
            tracker?.drawnTricks[id] = nil
            return (0, 1, 0)
        }
        let eased = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
        let skill = Double(trick.skill) / 100
        let wobble = (1 - skill) * 10 * sin(p * 26)
        let full = trick.skill >= 35 ? eased * 360 : sin(p * .pi) * 180
        let up = CGFloat(sin(p * .pi)) * fishHeight
        switch trick.trick {
        case .roll: return (full + wobble, 1, 0)
        case .spin: return (wobble, CGFloat(cos(full * .pi / 180)), 0)
        case .jump: return (sin(p * 2 * .pi) * 25 + wobble, 1, up * (0.8 + 0.8 * skill))
        case .flip: return (full + wobble, 1, up * 0.5)
        case .dance: return (sin(p * 8 * .pi) * (18 + 18 * skill), 1, abs(CGFloat(sin(p * 4 * .pi))) * fishHeight * 0.2)
        }
    }

    private func nearestFood(to p: CGPoint) -> (UUID, CGPoint)? {
        food.min { hypot($0.value.x - p.x, $0.value.y - p.y) < hypot($1.value.x - p.x, $1.value.y - p.y) }
            .map { ($0.key, $0.value) }
    }

    /// This fish's next frame. Each fish starts a little later, so they don't swim in step.
    func frame(for id: Fish.ID, index: Int, time: Double, bodyHeight: CGFloat, bodyHalfWidth: CGFloat,
               sandTop: CGFloat, tankScreens: CGFloat = 1) -> SwimBrain.Frame {
        var brain = brains[id] ?? SwimBrain()
        // A calm, normal speed in any length of tank, and each fish its own
        // pace (some a bit quicker, some slower), the same every time.
        let ownPace = 0.6 + 0.5 * CGFloat(id.uuid.0) / 255
        brain.pace = ownPace / max(1, tankScreens)
        brain.bodyHeight = bodyHeight
        brain.bodyHalfWidth = bodyHalfWidth
        brain.sandTop = sandTop
        let local = time + Double(index) * 7.3
        // Leaping out of the tank (Home draws the leap): hidden, then back in where it splashed.
        hidden.remove(id)
        if let leap = tracker?.drawnLeaps[id] {
            if Date.now >= leap.until {
                brain.place(at: leap.land, time: local)
                tracker?.drawnLeaps[id] = nil
            } else {
                hidden.insert(id)
            }
        }
        // Called by name: come to the glass.
        if let call = tracker?.drawnCalls[id] {
            tracker?.drawnCalls[id] = nil
            if Date.now.timeIntervalSince(call.at) < 2 { brain.react(to: call.point, time: local) }
        }
        if let tap = pendingTap, !tapped.contains(id) {
            brain.react(to: tap, time: local)
            tapped.insert(id)
        }
        // Food in the water: swim to the nearest flake and gobble it.
        if let (foodID, spot) = nearestFood(to: brain.mouth) {
            brain.chase(spot, time: local)
            if hypot(spot.x - brain.mouth.x, (spot.y - brain.mouth.y) * 0.7) < max(0.025, bodyHeight * 0.3) {
                eaten.insert(foodID)
                food[foodID] = nil
                brain.gulped(at: local)
                SoundPlayer.shared.play(.chomp, volume: 0.5)
            }
        }
        let frame = brain.advance(to: local)
        brains[id] = brain
        return frame
    }
}

/// The fish the child drew freehand, swimming in the home tank exactly as
/// drawn: tail swish, glides, turns, near and far.
struct DrawnFishLayer: View {
    let fishes: [Fish]
    let size: CGSize
    /// How far the tank is zoomed in. The swim shader turns each fish into
    /// pixels at its own size, so a zoomed tank would blow those pixels up;
    /// drawing them this much bigger (then shrinking back) keeps them sharp.
    var sharpness: CGFloat = 1
    /// The tank's tracker: food to chase and taps on the glass.
    var tracker: TankTracker? = nil

    @State private var swimmers = DrawnSwimmers()

    var body: some View {
        TimelineView(.animation(paused: fishes.isEmpty)) { timeline in
            let time = swimmers.clock(timeline.date)
            let _ = swimmers.sync(with: tracker, size: size, fishes: fishes.map(\.id))
            ZStack {
                ForEach(Array(fishes.enumerated()), id: \.element.id) { index, fish in
                    if let png = fish.art, let image = ArtImageCache.image(png), let cutout = ArtImageCache.cutout(png) {
                        sprite(image, cutout: cutout, fish: fish, index: index, time: time)
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func sprite(_ image: Image, cutout: CreatureCutout, fish: Fish, index: Int, time: Double) -> some View {
        // About fish-sized (not a giant sticker).
        // (…times the size the child picked for it.)
        let fishH = min(size.width * 0.12 / cutout.aspect, size.height * 0.11) * fish.sizeValue
        let fishW = fishH * cutout.aspect
        let f = swimmers.frame(for: fish.id, index: index, time: time,
                               bodyHeight: fishH / max(1, size.height),
                               bodyHalfWidth: fishW / 2 / max(1, size.width),
                               sandTop: 662 / Theme.designSize.height,
                               // How many screens long the tank is.
                               tankScreens: size.width / max(1, size.height * Theme.designSize.width / Theme.designSize.height))
        // Further back: clearly smaller (real depth).
        let scale = 1 - 0.5 * f.depth
        let turnSquash = 1 - 0.12 * (1 - abs(f.facing))
        let point = CGPoint(x: f.position.x * size.width, y: f.position.y * size.height)
        let _ = swimmers.report(fish.id, at: point, radius: max(fishW, fishH) / 2 * scale)
        let pose = swimmers.trickPose(for: fish.id, fishHeight: fishH)
        // Everything below is drawn `r` times bigger, then shrunk back (see `sharpness`).
        let r = min(3, max(1, sharpness))
        let w = fishW * r, h = fishH * r
        let pad = max(w, h) * 0.3

        image
            .resizable()
            .interpolation(.high)
            .frame(width: w, height: h)
            // Real eyes that blink and a mouth that gulps (they swish with the body).
            .overlay {
                if let face = fish.face {
                    DrawnFaceView(face: face, size: CGSize(width: w, height: h), time: time,
                                  seed: Double(index) * 0.37)
                }
            }
            // Light from above, shade below: a body, not a sticker.
            .overlay {
                LinearGradient(stops: [
                    .init(color: .white.opacity(0.3), location: 0),
                    .init(color: .white.opacity(0), location: 0.42),
                    .init(color: .black.opacity(0), location: 0.58),
                    .init(color: .black.opacity(0.22), location: 1),
                ], startPoint: .top, endPoint: .bottom)
                .mask { image.resizable() }
            }
            .padding(pad)
            .colorEffect(ShaderLibrary.aquaCaustics(.float(time), .float2(point.x * r, point.y * r), .float(0.32)))
            .distortionEffect(
                ShaderLibrary.aquaSwim(.float4(pad, pad, w, h), .float(f.phase), .float(f.bodyWave),
                                       .float(cutout.tailRoot), .float(f.tailSquash), .float(f.tailFlick)),
                maxSampleOffset: CGSize(width: w * 0.4, height: h * 0.3))
            .scaleEffect(x: f.facing * f.breathe * scale / r, y: f.breathe * scale * turnSquash / r)
            .rotationEffect(.radians(f.pitch))
            // Tricks (roll, spin, jump, flip, dance).
            .scaleEffect(x: pose.spin, y: 1)
            .rotationEffect(.degrees(pose.angle))
            .offset(y: -pose.hop)
            .opacity(swimmers.isHidden(fish.id) ? 0 : 1)
            .saturation(1 - 0.35 * f.depth)
            .brightness(-0.06 * f.depth)
            .blur(radius: f.depth * 1.6)
            .shadow(color: .black.opacity(0.14 * (1 - f.depth)), radius: 8, y: 10)
            .position(point)
            .accessibilityLabel("\(fish.name), swimming")
    }
}

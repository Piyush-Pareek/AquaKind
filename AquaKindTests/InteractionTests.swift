import CoreGraphics
import Foundation
import PencilKit
import SwiftUI
import Testing
@testable import AquaKind

@Suite("Naming a fish")
struct FishNameTests {
    @Test(arguments: [
        ("Sunny", "Sunny"),
        ("his name is Motu", "Motu"),
        ("chintu.", "Chintu"),
        ("नाम है गोलू", "गोलू"),
    ])
    func picksTheNameOutOfSpeech(_ heard: String, _ expected: String) {
        #expect(GameRules.nameFromSpeech(heard) == expected)
    }

    @Test func nothingUsefulHeard() {
        #expect(GameRules.nameFromSpeech("") == nil)
        #expect(GameRules.nameFromSpeech("123 ...") == nil)
    }

    @Test func renameKeepsGoodNamesAndRejectsBadOnes() {
        let game = GameState(store: .inMemory())
        let id = game.bubbles!.id
        #expect(game.renameFish(id, to: "  sunny "))
        #expect(game.bubbles?.name == "Sunny")
        #expect(!game.renameFish(id, to: "R2D2"))
        #expect(game.bubbles?.name == "Sunny")
    }
}

@Suite("Fish moves")
struct FishMovementTests {
    @Test func tracingTheOutlineCountsAndSnapsToTheCleanLine() {
        #expect(OutlineTracing.tracedFraction(of: PKDrawing()) == 0)

        // One stroke along each piece of the outline, plus a scribble in the middle.
        var pieces: [[CGPoint]] = [[]]
        for p in OutlineTracing.samples {
            if let last = pieces[pieces.count - 1].last, hypot(p.x - last.x, p.y - last.y) > 15 { pieces.append([]) }
            pieces[pieces.count - 1].append(p)
        }
        let tracing = pieces.filter { $0.count > 1 }.map(Self.stroke(through:))
        let scribble = Self.stroke(through: [CGPoint(x: 150, y: 110), CGPoint(x: 170, y: 120), CGPoint(x: 160, y: 130)])
        let drawing = PKDrawing(strokes: tracing + [scribble])

        #expect(OutlineTracing.tracedFraction(of: drawing) >= OutlineTracing.goal)
        // "Colour me!": the tracing becomes the clean outline; the scribble stays.
        #expect(OutlineTracing.removingTracingStrokes(from: drawing).strokes.count == 1)
        // A scribble alone doesn't count as tracing.
        #expect(OutlineTracing.tracedFraction(of: PKDrawing(strokes: [scribble])) < 0.1)
    }

    @Test func oldPaintedFishKeepTheirOutline() {
        var fish = Fish.newBubbles()
        #expect(!fish.hasOutline)            // white Bubbles: dotted guide
        fish.paint = .classic
        #expect(fish.hasOutline)             // painted before tracing existed
        fish.outlineDone = false
        #expect(!fish.hasOutline)
    }

    private static func stroke(through points: [CGPoint]) -> PKStroke {
        let controlPoints = points.enumerated().map { i, p in
            PKStrokePoint(location: p, timeOffset: Double(i) * 0.01, size: CGSize(width: 8, height: 8),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.marker, color: .black), path: PKStrokePath(controlPoints: controlPoints, creationDate: .now))
    }

    @Test func strokesOnTheOutlineAreKeptNotCutInHalf() {
        // A point just outside the body's edge (x 95) is still shown…
        #expect(BubblesFishView.bodyArtRegion.contains(CGPoint(x: 100, y: 0)))
        // …and so is one just past the tail's back edge (x -152 at the middle).
        #expect(BubblesFishView.tailArtRegion.contains(CGPoint(x: -158, y: 0)))
        // But open water far away is not.
        #expect(!BubblesFishView.bodyArtRegion.contains(CGPoint(x: 100, y: -100)))
    }

    @Test func tailTipInsideTheBodyPaintsTheBody() {
        // The tail's point (-80, 0) tucks under the body's edge (-95).
        #expect(BubblesFishView.part(at: CGPoint(x: -88, y: 0)) == .body)
    }

    @Test func swimStartsAndEndsWhereItShould() {
        let start = Date(timeIntervalSince1970: 0)
        let path = SwimPath(from: CGPoint(x: 300, y: 300), to: CGPoint(x: 700, y: 400), start: start)
        #expect(path.point(at: start) == CGPoint(x: 300, y: 300))
        #expect(path.point(at: start.addingTimeInterval(10)) == CGPoint(x: 700, y: 400))
        #expect((0.6...1.6).contains(path.duration))
    }

    @Test func mouthMeetsTheFingerAndStaysInOpenWater() {
        let finger = CGPoint(x: 600, y: 400)
        let right = SwimPath.target(forFinger: finger, facingLeft: false)
        #expect(right.x + SwimPath.mouth.x == finger.x)
        let left = SwimPath.target(forFinger: finger, facingLeft: true)
        #expect(left.x - SwimPath.mouth.x == finger.x)
        // A tap on the sand or a rail is clamped to open water.
        let clamped = SwimPath.target(forFinger: CGPoint(x: 5, y: 830), facingLeft: false)
        #expect(clamped == CGPoint(x: SwimPath.swimArea.minX, y: SwimPath.swimArea.maxY))
    }

    @Test func jumpInSceneDivesThenExploresBothWays() {
        let leap = ReleaseScene.pose(at: 0.4)
        let splash = ReleaseScene.pose(at: 1.45)
        #expect(leap.point.y < splash.point.y)           // falling into the water
        #expect(ReleaseScene.pose(at: 2.5).facing == 1)    // swimming right
        #expect(ReleaseScene.pose(at: 4.5).facing == -1)   // turned around
        let end = ReleaseScene.pose(at: ReleaseScene.duration + 1)
        #expect(end.point == CGPoint(x: 600, y: 420))      // centre of the tank, where the camera dives in
    }
}

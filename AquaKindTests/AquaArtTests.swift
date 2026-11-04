import Foundation
import PencilKit
import Testing
@testable import AquaKind

@Suite("Aqua Art: tapping a part")
struct FishPartTests {
    // Points are in the fish's SVG coordinates (centre of the body = 0, 0).
    @Test(arguments: [
        (CGPoint(x: 40, y: 0), FishPaint.Part.body),
        (CGPoint(x: -40, y: -30), .stripe),
        (CGPoint(x: 0, y: -50), .stripe),     // second stripe
        (CGPoint(x: -12, y: 38), .sideFin),
        (CGPoint(x: 0, y: -85), .fins),       // top fin
        (CGPoint(x: 10, y: 75), .fins),       // bottom fin
        (CGPoint(x: -140, y: 0), .tail),
    ])
    func findsThePart(_ point: CGPoint, _ expected: FishPaint.Part) {
        #expect(BubblesFishView.part(at: point) == expected)
    }

    @Test func waterAroundTheFishIsNotAPart() {
        #expect(BubblesFishView.part(at: CGPoint(x: 90, y: -90)) == nil)
        #expect(BubblesFishView.part(at: CGPoint(x: -160, y: 100)) == nil)
    }
}

@Suite("Aqua Art: saving")
struct PaintSavingTests {
    @Test func firstPaintPaysOnce() {
        let game = GameState(store: .inMemory())
        let id = game.bubbles!.id
        var paint = FishPaint()
        paint.colors[.body] = 0xFF8A4C

        #expect(game.paintFish(id, paint: paint, strokes: nil) == GameRules.firstPaintReward)
        #expect(game.bubbles?.isBlank == false)
        // Repainting later is free fun, no extra Moti.
        #expect(game.paintFish(id, paint: .classic, strokes: nil) == 0)
        #expect(game.data.moti == GameRules.firstPaintReward)
    }

    @Test func savingNothingPaysNothing() {
        let game = GameState(store: .inMemory())
        #expect(game.paintFish(game.bubbles!.id, paint: FishPaint(), strokes: nil) == 0)
        #expect(game.bubbles?.isBlank == true)
    }

    @Test func brushStrokesAloneCountAsPainting() {
        let game = GameState(store: .inMemory())
        let stroke = PKStroke(ink: PKInk(.marker, color: .orange), path: PKStrokePath(
            controlPoints: [
                PKStrokePoint(location: CGPoint(x: 100, y: 100), timeOffset: 0, size: CGSize(width: 10, height: 10), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2),
                PKStrokePoint(location: CGPoint(x: 160, y: 120), timeOffset: 0.1, size: CGSize(width: 10, height: 10), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2),
            ],
            creationDate: .now))
        let data = PKDrawing(strokes: [stroke]).dataRepresentation()

        #expect(game.paintFish(game.bubbles!.id, paint: FishPaint(), strokes: data) == GameRules.firstPaintReward)
        #expect(StrokeArt.image(for: data) != nil)
        // Saved and loaded again, the strokes survive.
        let reloaded = try! JSONDecoder().decode(SaveData.self, from: JSONEncoder().encode(game.data))
        #expect(reloaded.fish.first?.strokes == data)
    }

    @Test func oldSavesStillLoad() throws {
        // A save from before Aqua Art existed: no paintRewardPaid, no strokes.
        let old = #"{"onboarding":"done","childName":"Piyush","moti":5,"fish":[{"id":"6F1C6B0E-6C1B-4C59-9C59-1A2B3C4D5E6F","name":"Bubbles","kind":"bubbles","paint":{"colors":[]}}]}"#
        let data = try JSONDecoder().decode(SaveData.self, from: Data(old.utf8))
        #expect(data.childName == "Piyush")
        #expect(data.moti == 5)
        #expect(data.paintRewardPaid == false)
        #expect(data.shields == 2)
        #expect(data.fish.first?.isBlank == true)
    }
}

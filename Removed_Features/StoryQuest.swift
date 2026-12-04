import Foundation

/// Small goals for each chapter, so a chapter is more than waiting for Good
/// Days. Each one uses the feature that chapter brings (concept, section 3).
/// They never block the story: they pay stars and go in the Scrapbook.
enum Quest: String, Codable, CaseIterable, Identifiable {
    case callName, treat
    case pearls
    case bubbleReply, tankDay
    case feedFamily, familyPhoto
    case djBeat, showTrick
    case treasure
    case goodnight
    case festivalShow

    var id: String { rawValue }

    var chapter: Int {
        switch self {
        case .callName, .treat: 1
        case .pearls: 2
        case .bubbleReply, .tankDay: 3
        case .feedFamily, .familyPhoto: 4
        case .djBeat, .showTrick: 5
        case .treasure: 6
        case .goodnight: 7
        case .festivalShow: 8
        }
    }

    var title: String {
        switch self {
        case .callName: "Call Bubbles by his name"
        case .treat: "Give a treat after a trick"
        case .pearls: "Find Grandma Turtle's 3 pearls"
        case .bubbleReply: "Blow a bubble reply to Mumma"
        case .tankDay: "Do a Tank Day: fresh water"
        case .feedFamily: "Feed the whole family"
        case .familyPhoto: "Take a family photo"
        case .djBeat: "Make a beat at the DJ Party"
        case .showTrick: "Practise a trick for the party"
        case .treasure: "Find the old coin on an ocean walk"
        case .goodnight: "Say goodnight at bedtime"
        case .festivalShow: "Festival show: a trick from every fish"
        }
    }

    /// Where to do it (shown under the title).
    var hint: String {
        switch self {
        case .callName: "Play ✨ → Call a fish by its name"
        case .treat: "Double-tap a fish, then give a treat"
        case .pearls: "Go somewhere → Ocean walk"
        case .bubbleReply: "Play ✨ → Blow bubbles into the mic"
        case .tankDay: "Aqua Care → Water"
        case .feedFamily: "Food: one shake for every fish"
        case .familyPhoto: "Photo Booth or the camera in Just watch"
        case .djBeat: "Go somewhere → DJ party"
        case .showTrick: "Double-tap a fish"
        case .treasure: "Go somewhere → Ocean walk, far along"
        case .goodnight: "Come to the tank after bedtime"
        case .festivalShow: "Double-tap each fish"
        }
    }

    static let reward = 10

    static func forChapter(_ chapter: Int) -> [Quest] { allCases.filter { $0.chapter == chapter } }
}

extension GameRules {
    /// Mumma always has this id, so her castle room is ready before she arrives.
    static let mummaID = UUID(uuidString: "6D756D6D-6100-4000-8000-000000000001")!

    /// How much a fish trusts you at the start (0…100).
    static func startTrust(_ fish: Fish) -> Int {
        switch fish.kind {
        case .bubbles: 30
        case .family: 60
        case .round: 15
        }
    }

    /// From this much trust a fish eats right at your glove in the dive.
    static let gloveTrust = 50
}

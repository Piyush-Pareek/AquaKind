import CoreGraphics
import Foundation

// The Scrapbook notebook: real pages the child turns, with stickers they cut
// out with scissors and stick wherever they like. Saved on this iPad.

/// What a sticker shows.
enum StickerSource: Codable, Equatable, Hashable {
    case emoji(String)
    /// A photo in the Scrapbook (a file in `GameState.photosFolder`).
    case photo(String)
    case fish(Fish.ID)
    case badge(Badge)
}

/// A sticker stuck on a notebook page.
struct PlacedSticker: Codable, Identifiable, Equatable {
    var id = UUID()
    var source: StickerSource
    /// The shape the child cut out, in 0…1 of the sticker's square.
    /// Empty = a neat circle (the "quick cut").
    var cut: [CGPoint] = []
    /// Centre on the page, 0…1.
    var x: CGFloat = 0.5
    var y: CGFloat = 0.5
    var scale: CGFloat = 1
    /// Degrees.
    var rotation: Double = 0
    /// Held to lock: a locked sticker stays put (hold again to unlock).
    /// Optional so older saves still load.
    var locked: Bool? = nil

    var isLocked: Bool { locked ?? false }
}

/// One page of the notebook.
struct NotebookPage: Codable, Identifiable, Equatable {
    var id = UUID()
    var stickers: [PlacedSticker] = []
    /// The page colour: an index into `NotebookPaper.colours`.
    var paper = 0
    /// What the child wrote or doodled on the page (PencilKit drawing data,
    /// in page points from the top-left). nil = nothing written yet.
    /// Optional so older saves (made before writing existed) still load.
    var ink: Data? = nil
    /// Sticky notes on the page. Optional for the same reason as `ink`.
    var notes: [StickyNote]? = nil

    var stickyNotes: [StickyNote] { notes ?? [] }
    /// Nothing on it yet (the guide then says what to try).
    var isBlank: Bool { stickers.isEmpty && stickyNotes.isEmpty && ink == nil }
}

/// A sticky note stuck on a page: the child writes on it by hand, types on
/// it, or both. It can be moved about like a sticker and is kept with the page.
struct StickyNote: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Centre on the page, 0…1.
    var x: CGFloat = 0.5
    var y: CGFloat = 0.5
    /// Degrees: a little tilt so it looks stuck on by hand.
    var rotation: Double = 0
    /// An index into `StickyNote.colours`.
    var colour = 0
    /// Handwriting (PencilKit data, in the note's own square, see the editor's box).
    var ink: Data? = nil
    /// Typed words.
    var text: String? = nil
    // (Any field added later must be Optional or decoded with a default, so
    // notes already saved keep loading.)

    static let colours: [UInt32] = [
        0xFFF09A, // yellow
        0xFFC9DE, // pink
        0xCDEBFF, // blue
        0xD4F7C9, // green
        0xFFD9A8, // orange
    ]

    static func colour(_ index: Int) -> UInt32 { colours[((index % colours.count) + colours.count) % colours.count] }

    /// No handwriting and no words: an empty note is taken off again.
    var isEmpty: Bool {
        ink == nil && (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Plain paper in soft colours the child picks for each page (no lines).
enum NotebookPaper {
    static let colours: [UInt32] = [
        0xFFFDF6, // cream
        0xFFE4EC, // pink
        0xDDF7EC, // mint
        0xDDF1FF, // sky
        0xFFF6C8, // lemon
        0xEDE6FF, // lilac
        0xFFE6D3, // peach
        0xE8F0E0, // sage
        0x2B3A55, // night (dark page)
    ]

    static func colour(_ index: Int) -> UInt32 { colours[((index % colours.count) + colours.count) % colours.count] }
    static func isDark(_ index: Int) -> Bool { colour(index) == 0x2B3A55 }
}

/// Emoji stickers, in groups the child can flip through.
enum StickerCatalog {
    struct Shelf: Identifiable {
        let name: String
        let icon: String
        let emojis: [String]
        var id: String { name }
    }

    static let shelves: [Shelf] = [
        Shelf(name: "Sea", icon: "🐠", emojis: ["🐠", "🐟", "🐡", "🦈", "🐙", "🦑", "🦐", "🦞", "🦀", "🐚", "🪸", "🐬", "🐳", "🐋", "🦭", "🐢", "🪼", "🌊", "🫧", "⚓️", "🏝️", "🧜‍♀️", "🧜‍♂️", "🛟", "🚤", "⛵️", "🐊", "🦦"]),
        Shelf(name: "Animals", icon: "🐼", emojis: ["🐶", "🐱", "🐰", "🐼", "🐨", "🦁", "🐯", "🐮", "🐷", "🐸", "🐵", "🐔", "🐧", "🐦", "🦆", "🦉", "🦋", "🐝", "🐞", "🐌", "🦄", "🐘", "🦒", "🦓", "🐿️", "🦔", "🐾", "🦚"]),
        Shelf(name: "Nature", icon: "🌿", emojis: ["🌿", "🍀", "🌱", "🌵", "🌴", "🌳", "🌸", "🌺", "🌻", "🌼", "🌷", "🌹", "🪷", "🍁", "🍄", "🌈", "☀️", "🌙", "⭐️", "🌟", "✨", "☁️", "⛅️", "🌧️", "❄️", "🔥", "💧", "🌍"]),
        Shelf(name: "Food", icon: "🍉", emojis: ["🍎", "🍌", "🍉", "🍇", "🍓", "🥭", "🍍", "🥥", "🍒", "🍑", "🥕", "🌽", "🍕", "🍔", "🍟", "🍿", "🍩", "🍪", "🎂", "🧁", "🍦", "🍭", "🍬", "🍫", "🥛", "🧃", "🍵", "🥟"]),
        Shelf(name: "Faces", icon: "😀", emojis: ["😀", "😃", "😄", "😁", "😆", "😊", "😇", "🥰", "😍", "🤩", "😘", "😋", "😜", "🤪", "😎", "🤓", "🥳", "😴", "🤗", "🤔", "😮", "😢", "😭", "😡", "🤠", "👻", "🤖", "👽"]),
        Shelf(name: "Love", icon: "💛", emojis: ["❤️", "🧡", "💛", "💚", "💙", "💜", "🩷", "🤍", "💖", "💗", "💝", "💕", "💞", "💌", "💐", "🫶", "👍", "👏", "🙌", "✌️", "🤞", "👋", "💪", "🙏", "⭐️", "💯", "✅", "🎯"]),
        Shelf(name: "Party", icon: "🎉", emojis: ["🎉", "🎊", "🎈", "🎁", "🎀", "🏆", "🥇", "🏅", "🎖️", "👑", "💎", "🪄", "🎵", "🎶", "🎸", "🥁", "🎹", "🎨", "🖍️", "✏️", "📚", "⚽️", "🏏", "🏀", "🪁", "🧸", "🪀", "🎮"]),
        Shelf(name: "India", icon: "🪔", emojis: ["🪔", "🎆", "🎇", "🪅", "🥭", "🍛", "🍚", "🫓", "🥘", "🍵", "🛕", "🕌", "🏏", "🐘", "🦚", "🐅", "🪷", "🌶️", "🥥", "🛺", "🚂", "🎪", "🪘", "🧿", "🌼", "🏵️", "🇮🇳", "🙏"]),
        Shelf(name: "Things", icon: "🚀", emojis: ["🚀", "✈️", "🚁", "🚗", "🚌", "🚲", "🛸", "🏠", "🏰", "⛺️", "🎡", "🎢", "🌋", "🗻", "🏖️", "🧭", "🔭", "🔬", "💡", "⏰", "📷", "🎒", "👒", "🕶️", "☂️", "🧩", "🪐", "🌠"]),
    ]
}

import SwiftUI

/// Aqua Art (Create). Opened from the "What shall we make?" card over the
/// home tank, it goes straight to the paper:
///   draw (or start from an outline) → ✓ → "You made a fish!" → into the tank.
/// The first time, it opens on white Bubbles instead (the story).
///
/// (Older versions are in Removed_Features/AquaArt_Old and AquaArt_Hub.)
/// Something made before, opened again to change it.
enum ArtEdit: Equatable {
    case fish(Fish.ID)
    case art(TankArt.ID)
}

struct AquaArtView: View {
    /// Called after a plant outline is planted, with the plant and the stars earned.
    var onPlanted: (PlantKind, Int) -> Void
    /// Called after a decoration, or a plant the child drew, is put in the tank.
    var onMade: (Int) -> Void
    /// Called after a fish jumps into the tank, with the fish and the stars
    /// earned. The presenter closes Aqua Art (without animation, so the dive
    /// into the water flows straight into the home tank).
    var onFinish: (Fish.ID, Int) -> Void

    private enum Route: Equatable {
        case colourFish(Fish.ID)
        case draw(ArtCategory)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(GameState.self) private var game
    /// Decided once, when Aqua Art opens. (Home redraws while it's open: as
    /// soon as Bubbles has colours he's no longer "blank", and without this
    /// the page would jump to "draw a new fish" right after his ✓.)
    @State private var route: Route
    private let edit: ArtEdit?
    /// Discover & Build: the real thing the child chose to make (docs/Theme_Discover.md).
    private let discovery: Discovery?

    /// - Parameters:
    ///   - fishID: colour this outline fish (Bubbles, in the story).
    ///   - create: otherwise, draw one of these (a fish if nothing is given).
    init(fishID: Fish.ID? = nil,
         create: ArtCategory = .fish,
         edit: ArtEdit? = nil,
         discovery: Discovery? = nil,
         onPlanted: @escaping (PlantKind, Int) -> Void = { _, _ in },
         onMade: @escaping (Int) -> Void = { _ in },
         onFinish: @escaping (Fish.ID, Int) -> Void = { _, _ in }) {
        _route = State(initialValue: fishID.map { .colourFish($0) } ?? .draw(create))
        self.edit = edit
        self.discovery = discovery
        self.onPlanted = onPlanted
        self.onMade = onMade
        self.onFinish = onFinish
    }

    var body: some View {
        Group {
            if let edit {
                editing(edit)
            } else {
                normal
            }
        }
        .statusBarHidden()
    }

    /// Opening something made before: a drawn one on its page (lines and
    /// colours), a painted outline fish on its outline.
    @ViewBuilder
    private func editing(_ edit: ArtEdit) -> some View {
        switch edit {
        case .fish(let id):
            if game.data.fish.first(where: { $0.id == id })?.isDrawn == true {
                FreeDrawStudio(category: .fish, fishID: id, onBack: { dismiss() }, onFish: onFinish, onPlaced: onMade)
            } else {
                FishColourStudio(fishID: id, isNew: false, onBack: { dismiss() }, onDone: onFinish)
            }
        case .art(let id):
            let category: ArtCategory = game.data.art.first(where: { $0.id == id })?.category == .plant ? .plant : .decor
            FreeDrawStudio(category: category, artID: id, onBack: { dismiss() }, onFish: onFinish, onPlaced: onMade)
        }
    }

    @ViewBuilder
    private var normal: some View {
        Group {
            switch route {
            case .colourFish(let id):
                FishColourStudio(fishID: id, isNew: false, onBack: { dismiss() }, onDone: onFinish)
            case .draw(let category):
                FreeDrawStudio(category: category, discovery: discovery, onBack: { dismiss() }, onFish: onFinish, onPlaced: onMade)
            }
        }
        .statusBarHidden()
    }
}

#Preview(traits: .landscapeLeft) {
    let game = GameState(store: .inMemory())
    return AquaArtView(create: .fish).environment(game)
}

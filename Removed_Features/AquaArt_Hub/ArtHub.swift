import SwiftUI

/// What Aqua Art makes. Each has its own job in the tank.
enum ArtCategory: String, CaseIterable, Identifiable {
    case fish, plant, decor
    var id: String { rawValue }

    var title: String {
        switch self {
        case .fish: "Fish"
        case .plant: "Plants"
        case .decor: "Decor"
        }
    }

    var icon: String {
        switch self {
        case .fish: "fish.fill"
        case .plant: "leaf.fill"
        case .decor: "house.fill"
        }
    }

    var colour: Color {
        switch self {
        case .fish: Theme.sunshine
        case .plant: Theme.mint
        case .decor: Theme.pink
        }
    }

    /// What it does in the tank.
    var role: String {
        switch self {
        case .fish: "Swims, has a name and a personality"
        case .plant: "Grows from the sand and sways"
        case .decor: "Sits on the sand. Fish hide and sleep in it"
        }
    }

    var drawTitle: String {
        switch self {
        case .fish: "Draw your own fish"
        case .plant: "Draw your own plant"
        case .decor: "Draw your own decoration"
        }
    }

    var drawBlurb: String {
        switch self {
        case .fish: "Any fish or sea creature"
        case .plant: "Leaves, flowers, anything"
        case .decor: "A house, a boat, a rock…"
        }
    }

    var drawPrompt: StoryLine {
        switch self {
        case .fish: StoryLine(text: "Draw a fish, or any sea creature! Draw it big, and colour it in.", feeling: .excited)
        case .plant: StoryLine(text: "Draw a plant, growing up from the bottom! Leaves, flowers, anything.", feeling: .excited)
        case .decor: StoryLine(text: "Draw something for our tank: a house, a boat, a rock…", feeling: .excited)
        }
    }
}

/// Aqua Art's first screen: pick Fish, Plants or Decor, then start one:
/// draw your own, colour an outline, or open one you already made.
struct ArtHub: View {
    @Binding var category: ArtCategory
    var onClose: () -> Void
    var onNewFish: (FishShape) -> Void
    var onDrawFish: (Fish.ID?) -> Void
    var onColourFish: (Fish.ID) -> Void
    var onColourPlant: (PlantKind) -> Void
    var onColourDecor: (DecorOutline, TankArt.ID?) -> Void
    var onDrawItem: (ArtCategory, TankArt.ID?) -> Void

    @Environment(GameState.self) private var game

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    BackCircleButton(label: "Back to the tank", action: onClose)
                    Text("What shall we make?").font(Theme.font(34))
                    Spacer()
                    StatusPill(value: game.data.moti, label: "Moti") { MotiIcon() }
                }
                categoryTabs
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        sectionTitle("Start a new one")
                        if !roomForNew { fullNotice }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                drawCard
                                outlineCards
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, 4)
                        }
                        if hasOwn {
                            sectionTitle(category == .fish ? "Your fish" : "Made by you")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 16) { ownCards }
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 4)
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
        .animation(.spring(duration: 0.35), value: category)
    }

    // MARK: Fish | Plants | Decor

    private var categoryTabs: some View {
        HStack(spacing: 14) {
            ForEach(ArtCategory.allCases) { c in
                let selected = c == category
                Button { category = c } label: {
                    HStack(spacing: 12) {
                        Image(systemName: c.icon)
                            .font(.system(size: 28, weight: .bold))
                            .frame(width: 52, height: 52)
                            .background(Circle().fill(selected ? .white : c.colour.opacity(0.5)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.title).font(Theme.font(24))
                            Text(c.role)
                                .font(Theme.font(13, .bold))
                                .foregroundStyle(Theme.ink.opacity(0.75))
                                .lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity)
                    .frame(height: 92)
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(selected ? c.colour : Theme.cream))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(selected ? Theme.ink : Theme.ink.opacity(0.25), lineWidth: selected ? 4 : 2))
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.ink).offset(y: selected ? 6 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(c.title). \(c.role)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(Theme.font(22))
    }

    // MARK: Start a new one

    private var roomForNew: Bool {
        category == .fish ? game.canAddFish : game.hasRoom
    }

    private var fullNotice: some View {
        Label(fullText, systemImage: "lock.fill")
            .font(Theme.font(16, .bold))
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background(Capsule().fill(Theme.lemon))
    }

    private var fullText: String {
        let tank = game.tankSize.name.lowercased()
        if let target = GameRules.nextChapterTarget(goodDays: game.data.goodDays) {
            return "Your \(tank) is full! \(target) Good Days makes it bigger."
        }
        return "Your \(tank) is full!"
    }

    /// The first card is always "draw your own".
    private var drawCard: some View {
        Button {
            if category == .fish { onDrawFish(nil) } else { onDrawItem(category, nil) }
        } label: {
            VStack(spacing: 10) {
                Image(systemName: "hand.draw.fill")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 100, height: 100)
                    .background(Circle().fill(category.colour))
                Text(category.drawTitle)
                    .font(Theme.font(19))
                    .multilineTextAlignment(.center)
                Text(category.drawBlurb)
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.7))
            }
            .padding(14)
            .frame(width: 220, height: 250)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Theme.ink, style: StrokeStyle(lineWidth: 4, dash: [12, 8])))
        }
        .buttonStyle(.plain)
        .disabled(!roomForNew)
        .opacity(roomForNew ? 1 : 0.45)
    }

    @ViewBuilder
    private var outlineCards: some View {
        switch category {
        case .fish:
            ForEach(FishShape.allCases) { shape in
                outlineCard(title: shape.title, blurb: shape.blurb, enabled: roomForNew) {
                    BubblesFishView(paint: FishPaint(), scale: 0.55)
                        .scaleEffect(x: shape.stretch.width, y: shape.stretch.height)
                } action: { onNewFish(shape) }
            }
        case .plant:
            ForEach(PlantKind.allCases) { kind in
                let planted = game.data.plants.first { $0.kind == kind }
                outlineCard(title: kind.title, blurb: planted == nil ? kind.spot : "In your tank: tap to recolour",
                            enabled: planted != nil || roomForNew) {
                    PlantView(kind: kind, paint: planted?.paint ?? PlantPaint(), scale: 0.3)
                } action: { onColourPlant(kind) }
            }
        case .decor:
            ForEach(DecorOutline.allCases) { outline in
                outlineCard(title: outline.title, blurb: outline.blurb, enabled: roomForNew) {
                    DecorOutlineView(outline: outline, paint: [:], scale: 0.42)
                } action: { onColourDecor(outline, nil) }
            }
        }
    }

    private func outlineCard<Art: View>(title: String, blurb: String, enabled: Bool,
                                        @ViewBuilder art: () -> Art, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                art()
                    .frame(width: 190, height: 170)
                    .clipped()
                Text(title).font(Theme.font(19))
                Text(blurb)
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(12)
            .frame(width: 220, height: 250)
            .chunkyCard(cornerRadius: 24, shadow: 6)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .accessibilityLabel("Colour a \(title.lowercased()). \(blurb)")
    }

    // MARK: Yours

    private var ownArt: [TankArt] {
        game.data.art.filter { $0.category == (category == .plant ? .plant : .decor) }
    }

    private var hasOwn: Bool {
        category == .fish ? !game.data.fish.isEmpty : !ownArt.isEmpty
    }

    @ViewBuilder
    private var ownCards: some View {
        if category == .fish {
            ForEach(game.data.fish) { fish in
                ownCard(title: fish.name, blurb: fish.isDrawn ? "Drawn by you" : "\(fish.traits.emoji) \(fish.traits.title)") {
                    FishPortrait(fish: fish, width: 170)
                } action: {
                    if fish.isDrawn { onDrawFish(fish.id) } else { onColourFish(fish.id) }
                }
            }
        } else {
            ForEach(ownArt) { item in
                ownCard(title: item.title, blurb: item.inTank ? "\(item.row.title) of the tank" : "Put away") {
                    TankArtPiece(item: item, height: 130)
                } action: {
                    if let outline = item.outline { onColourDecor(outline, item.id) } else { onDrawItem(category, item.id) }
                }
            }
        }
    }

    private func ownCard<Art: View>(title: String, blurb: String, @ViewBuilder art: () -> Art,
                                    action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                art()
                    .frame(width: 170, height: 140)
                Text(title).font(Theme.font(18)).lineLimit(1)
                Text(blurb)
                    .font(Theme.font(13, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.7))
                    .lineLimit(1)
            }
            .padding(12)
            .frame(width: 200, height: 220)
            .chunkyCard(cornerRadius: 24, shadow: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(title)")
    }
}

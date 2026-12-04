import SwiftUI

/// The start of Aqua Art: who shall we colour today? Pick one of your fish,
/// make a new one, or colour a plant. A new fish gets its shape (outline)
/// and what it's like (personality) here, once.
struct FishChooser: View {
    var onPick: (Fish.ID) -> Void
    var onNew: (FishShape, Personality) -> Void
    var onPlants: () -> Void
    var onClose: () -> Void

    @Environment(GameState.self) private var game
    @State private var makingNew = false
    @State private var shape = FishShape.bubbly
    @State private var personality: Personality?

    var body: some View {
        ZStack {
            TankBackdrop(style: .plain).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                header
                if makingNew {
                    newFishStep
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    pickStep
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .foregroundStyle(Theme.ink)
        .animation(.spring(duration: 0.4), value: makingNew)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                if makingNew { makingNew = false } else { onClose() }
            } label: {
                Image(systemName: "arrow.left")
                    .font(.system(size: 22, weight: .heavy))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Theme.cream))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                    .background(Circle().fill(Theme.ink).offset(y: 5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(makingNew ? "Back to your fish" : "Back to the tank")
            Text(makingNew ? "Make a new fish" : "Who shall we colour today?")
                .font(Theme.font(34))
            Spacer()
        }
    }

    // MARK: Step 1: pick

    private var pickStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your fish").font(Theme.font(22))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(game.data.fish) { fish in fishCard(fish) }
                    newFishCard
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 4)
            }
            Text("Or make something for the tank").font(Theme.font(22))
            plantsCard
        }
    }

    private func fishCard(_ fish: Fish) -> some View {
        Button { onPick(fish.id) } label: {
            VStack(spacing: 8) {
                FishPortrait(fish: fish, width: 170)
                    .frame(height: 140)
                Text(fish.name).font(Theme.font(20))
                Text("\(fish.traits.emoji) \(fish.traits.title)")
                    .font(Theme.font(14, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.7))
            }
            .frame(width: 210, height: 230)
            .chunkyCard(cornerRadius: 24, shadow: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Colour \(fish.name)")
    }

    private var newFishCard: some View {
        let room = game.canAddFish
        return Button { makingNew = true } label: {
            VStack(spacing: 10) {
                Image(systemName: room ? "plus.circle.fill" : "lock.fill")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(room ? Theme.tangerine : Theme.ink.opacity(0.4))
                Text(room ? "Make a new fish" : "Tank is full").font(Theme.font(20))
                Text(roomText)
                    .font(Theme.font(13, .bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.ink.opacity(0.7))
            }
            .padding(14)
            .frame(width: 210, height: 230)
            .chunkyCard(cornerRadius: 24, shadow: 6)
        }
        .buttonStyle(.plain)
        .disabled(!room)
        .accessibilityHint(roomText)
    }

    private var roomText: String {
        let size = game.tankSize
        let tank = size.name.lowercased()
        if game.canAddFish { return "\(game.data.fish.count) of \(size.maxFish) fish in your \(tank)" }
        if let target = GameRules.nextChapterTarget(goodDays: game.data.goodDays) {
            return "Your \(tank) is full! \(target) Good Days makes it bigger."
        }
        return "Your \(tank) is full!"
    }

    private var plantsCard: some View {
        Button(action: onPlants) {
            HStack(spacing: 16) {
                PlantView(kind: .lotus, paint: PlantPaint(), scale: 0.17)
                    .frame(width: 70, height: 100)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Colour a plant").font(Theme.font(20))
                    Text("Weeds, lotus and grass for the tank")
                        .font(Theme.font(14, .bold))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .frame(width: 420, height: 130)
            .chunkyCard(cornerRadius: 24, shadow: 6)
        }
        .buttonStyle(.plain)
    }

    // MARK: Step 2: a new fish (shape + personality), once

    private var newFishStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("1. Pick its shape").font(Theme.font(22))
            HStack(spacing: 14) {
                ForEach(FishShape.allCases) { s in shapeCard(s) }
            }
            Text("2. What is it like?").font(Theme.font(22))
                .padding(.top, 6)
            HStack(spacing: 12) {
                ForEach(Personality.allCases) { p in personalityCard(p) }
            }
            HStack {
                Spacer()
                Button {
                    if let personality { onNew(shape, personality) }
                } label: {
                    Label(personality == nil ? "Pick what it's like" : "Start colouring!",
                          systemImage: "paintbrush.pointed.fill")
                }
                .buttonStyle(.chunky)
                .disabled(personality == nil)
            }
            .padding(.top, 8)
        }
        .animation(.spring(duration: 0.3), value: shape)
        .animation(.spring(duration: 0.3), value: personality)
    }

    private func shapeCard(_ s: FishShape) -> some View {
        let selected = s == shape
        return Button { shape = s } label: {
            VStack(spacing: 6) {
                // The dotted outline the child will trace, in this shape.
                BubblesFishView(paint: FishPaint(), scale: 0.5)
                    .scaleEffect(x: s.stretch.width, y: s.stretch.height)
                    .frame(width: 176, height: 130)
                Text(s.title).font(Theme.font(18))
                Text(s.blurb)
                    .font(Theme.font(12, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.65))
            }
            .frame(width: 200, height: 196)
            .background(cardBackground(selected))
            .overlay(cardBorder(selected))
            .scaleEffect(selected ? 1.04 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(s.title) shape. \(s.blurb)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func personalityCard(_ p: Personality) -> some View {
        let selected = p == personality
        return Button { personality = p } label: {
            VStack(spacing: 6) {
                Text(p.emoji).font(.system(size: 44))
                Text(p.title).font(Theme.font(18))
                Text(p.blurb)
                    .font(Theme.font(12, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(10)
            .frame(width: 196, height: 150)
            .background(cardBackground(selected))
            .overlay(cardBorder(selected))
            .scaleEffect(selected ? 1.04 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(p.title). \(p.blurb)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func cardBackground(_ selected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(selected ? Theme.sunshine.opacity(0.5) : Theme.cream)
    }

    private func cardBorder(_ selected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(selected ? Theme.ink : Theme.ink.opacity(0.25), lineWidth: selected ? 4 : 2)
    }
}

/// A fish as a flat picture in its own shape, fitted to a width.
struct FishPortrait: View {
    var fish: Fish
    var width: CGFloat

    var body: some View {
        let stretch = fish.bodyShape.stretch
        let scale = width / (BubblesFishView.box.width * max(1, stretch.width))
        BubblesFishView(paint: fish.paint, strokes: fish.strokes, outlineDone: fish.hasOutline,
                        ownOutline: fish.ownOutline ?? false, scale: scale)
            .scaleEffect(x: stretch.width, y: stretch.height)
    }
}

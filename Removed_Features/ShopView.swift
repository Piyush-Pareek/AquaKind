import SwiftUI

/// The Shop: spend stars on decorations for the tank.
/// Prototype: 2-Daily-16-shop.
struct ShopView: View {
    var onGo: (HomeScreen?) -> Void

    @Environment(GameState.self) private var game
    @State private var justBought: DecorKind?

    private let columns = [GridItem(.adaptive(minimum: 230, maximum: 280), spacing: 18)]

    var body: some View {
        DailyScaffold(title: "Shop", subtitle: "Buy decorations with stars from caring for your fish") {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(DecorKind.allCases) { kind in card(kind) }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 4)

                HStack(spacing: 14) {
                    Image(systemName: "info.circle.fill").font(.system(size: 24, weight: .bold))
                    Text("Earn stars by feeding, cleaning and playing.")
                        .font(Theme.font(17, .bold))
                    Spacer()
                    Button("My Creations") { onGo(.inventory) }.buttonStyle(.chunkySecondary)
                }
                .padding(18)
                .chunkyCard(cornerRadius: 24, shadow: 5)
                .padding(.top, 8)
            }
        }
        .sensoryFeedback(.success, trigger: justBought)
    }

    private func card(_ kind: DecorKind) -> some View {
        let owned = game.owns(kind)
        let afford = game.canAfford(kind)
        return VStack(spacing: 8) {
            Text(kind.emoji)
                .font(.system(size: 64))
                .frame(height: 84)
                .scaleEffect(justBought == kind ? 1.2 : 1)
            Text(kind.title).font(Theme.font(20))
            Text(kind.blurb)
                .font(Theme.font(13, .bold))
                .foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text("\(kind.space) space").font(Theme.font(13, .bold)).foregroundStyle(Theme.ink.opacity(0.6))
            if owned {
                Label(isInTank(kind) ? "In your tank" : "In your things", systemImage: "checkmark.circle.fill")
                    .font(Theme.font(17, .bold))
                    .foregroundStyle(Theme.leafDark)
                    .frame(height: 50)
            } else {
                Button {
                    if game.buy(kind) {
                        withAnimation(.spring(duration: 0.4)) { justBought = kind }
                    }
                } label: {
                    Text(afford ? "Buy · \(kind.price) ⭐" : "\(kind.price) ⭐")
                }
                .buttonStyle(.chunky)
                .disabled(!afford)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 300)
        .chunkyCard(cornerRadius: 26, shadow: 6)
        .accessibilityElement(children: .combine)
    }

    private func isInTank(_ kind: DecorKind) -> Bool {
        game.data.decor.first { $0.kind == kind }?.inTank ?? false
    }
}

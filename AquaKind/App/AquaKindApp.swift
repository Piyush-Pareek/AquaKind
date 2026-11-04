import SwiftUI

@main
struct AquaKindApp: App {
    @State private var game: GameState = {
        let game = GameState()
        // Launch with "-resetGame" (Xcode: Scheme > Run > Arguments) to start over.
        if ProcessInfo.processInfo.arguments.contains("-resetGame") {
            game.reset()
        }
        return game
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(game)
                .preferredColorScheme(.light)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                // Start loading the 3D fish now so it's ready for the tank.
                .task { Fish3DLibrary.shared.preload() }
        }
    }
}

/// Shows onboarding until the child has a name, then the tank.
struct RootView: View {
    @Environment(GameState.self) private var game

    var body: some View {
        Group {
            switch game.data.onboarding {
            case .name: NameView()
            case .done: HomeView()
            }
        }
        .animation(.easeInOut(duration: 0.4), value: game.data.onboarding)
    }
}

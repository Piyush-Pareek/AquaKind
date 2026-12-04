import SwiftUI

@main
struct AquaKindApp: App {
    @State private var game: GameState = {
        let game = GameState()
        // Launch with "-resetGame" (Xcode: Scheme > Run > Arguments) to start over.
        if ProcessInfo.processInfo.arguments.contains("-resetGame") {
            game.reset()
        }
#if DEBUG
// Launch with "-demoFish" to add two friends (Sunny and Neela) for testing the tank.
if ProcessInfo.processInfo.arguments.contains("-demoFish") {
    game.addDemoFish()
}
// Launch with "-mealsAnyTime" to test feeding whatever the time of day.
game.mealsAnyTime = ProcessInfo.processInfo.arguments.contains("-mealsAnyTime")
#endif
        return game
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(game)
                .preferredColorScheme(.light)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)

        }
    }
}

/// The logo first (every launch), then onboarding — name → story → build
/// the tank — and then the tank.
struct RootView: View {
    @Environment(GameState.self) private var game
    @AppStorage(GuideSettings.splash) private var splashOn = true
    @State private var splashDone = false

    var body: some View {
        ZStack {
            // The game only starts once the logo is gone (so the story's voice
            // and the tank's music don't begin under it).
            if splashOn && !splashDone {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.5)) { splashDone = true }
                }
                .transition(.opacity)
                .zIndex(1)
            } else {
                Group {
                    switch game.data.onboarding {
                    case .name: NameView()
                    case .story: IntroStoryView()
                    case .build: BuildTankView()
                    case .done: HomeView()
                    }
                }
                .animation(.easeInOut(duration: 0.4), value: game.data.onboarding)
            }
        }
    }
}

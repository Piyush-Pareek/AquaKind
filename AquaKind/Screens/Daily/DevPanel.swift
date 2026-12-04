import SwiftUI

/// Testing tools for the team (passcode 2007): add stars,
/// finish today, master every trick, get every decoration…
struct DevPanel: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var unlocked = false
    @State private var wrong = false
    @State private var note: String?
    @State private var confirmReset = false
    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    @AppStorage(GuideSettings.story) private var storyRaw = IntroStoryMode.animated.rawValue
    @AppStorage(GuideSettings.splash) private var splashOn = true
    @AppStorage("home.wideTank") private var wideTankOn = true

    var body: some View {
        ZStack {
            Color(hex: 0x1E2A38).ignoresSafeArea()
            if unlocked { tools } else { gate }
        }
        .statusBarHidden()
    }

    // MARK: Passcode

    private var gate: some View {
        VStack(spacing: 18) {
            Text("🛠 Developer mode").font(Theme.font(32)).foregroundStyle(.white)
            Text("Enter the team passcode").font(Theme.font(18, .bold)).foregroundStyle(.white.opacity(0.8))
            Text(String(repeating: "●", count: code.count) + String(repeating: "○", count: max(0, 4 - code.count)))
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .foregroundStyle(wrong ? Theme.alertRed : .white)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(78), spacing: 12), count: 3), spacing: 12) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "✕"], id: \.self) { key in
                    Button { press(key) } label: {
                        Text(key)
                            .font(Theme.font(26))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 78, height: 62)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cream))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func press(_ key: String) {
        wrong = false
        switch key {
        case "⌫": if !code.isEmpty { code.removeLast() }
        case "✕": dismiss()
        default:
            guard code.count < 4 else { return }
            code += key
            if code.count == 4 {
                if code == GameState.devPasscode {
                    withAnimation { unlocked = true }
                } else {
                    wrong = true
                    code = ""
                }
            }
        }
    }

    // MARK: Tools

    private var tools: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("🛠 Developer mode").font(Theme.font(30)).foregroundStyle(.white)
                Spacer()
                Text("Stars \(game.data.stars) · Good Days \(game.data.goodDays)")
                    .font(Theme.font(16, .bold))
                    .foregroundStyle(.white.opacity(0.85))
                Button("Close") { dismiss() }.buttonStyle(.chunky)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Only what the team really uses while testing.
                    section("Themes") {
                        tool(game.themesOpen ? "✓ Themes unlocked" : "Unlock themes") {
                            _ = game.openThemes()
                            note = "Themes unlocked"
                        }
                        tool("Lock themes again") {
                            game.devLockThemes()
                            note = game.meetsThemeGoal ? "Locked, but My Tank already meets the goal, so it opens again" : "Themes locked"
                        }
                    }
                    section("Themes date: \(game.themeToday.formatted(date: .abbreviated, time: .omitted))") {
                        tool("−7 days") { game.themeDayShift -= 7 }
                        tool("+1 day") { game.themeDayShift += 1 }
                        tool("+7 days") { game.themeDayShift += 7 }
                        tool(game.themeDayShift == 0 ? "✓ Today" : "Today") { game.themeDayShift = 0 }
                        ForEach(ThemeDay.all) { theme in
                            tool("\(theme.emoji) \(theme.name)") { jumpTo(theme) }
                        }
                    }
                    section("Aquarium size (now \(game.data.tankLook.isOldTank ? "old tank" : "size \(game.data.tankLook.sizeLevel + 1)"), \(game.spaceTotal) things)") {
                        ForEach(0...TankLook.maxSize, id: \.self) { level in
                            let on = !game.data.tankLook.isOldTank && game.data.tankLook.sizeLevel == level
                            tool(on ? "✓ Size \(level + 1)" : "Size \(level + 1)") {
                                game.devSetTankSize(level)
                                note = "Aquarium is now size \(level + 1)"
                            }
                        }
                    }
                    section("Today") {
                        tool("Finish all missions (Good Day)") { game.devFinishToday() }
                        tool("Start a new day") { game.devNewDay() }
                        tool("Fed and clean now") { game.devFillNeeds() }
                        Toggle(isOn: Binding(get: { game.mealsAnyTime }, set: { game.mealsAnyTime = $0 })) {
                            Text("Meals open any time").font(Theme.font(16, .bold)).foregroundStyle(.white)
                        }
                        .frame(width: 300)
                    }
                    section("Time of day") {
                        tool(game.devClock == .auto ? "✓ Real clock" : "Real clock") { game.devClock = .auto }
                        tool(game.devClock == .day ? "✓ Day" : "Day") { game.devClock = .day }
                        tool(game.devClock == .night ? "✓ Night (fish sleep)" : "Night (fish sleep)") { game.devClock = .night }
                    }
                    section("Fish and stars") {
                        tool("Add 4 fish now") { game.devAddFourFish() }
                        tool("Remove extra fish") { game.devRemoveExtraFish() }
                        tool("+100 stars") { game.devAddStars(100) }
                    }
                    section("Guide") {
                        ForEach(GuideKind.allCases) { kind in
                            tool(guideRaw == kind.rawValue ? "✓ \(kind.devTitle)" : kind.devTitle) { guideRaw = kind.rawValue }
                        }
                        ForEach(GuideVoiceMode.allCases) { mode in
                            tool(voiceRaw == mode.rawValue ? "✓ \(mode.devTitle)" : mode.devTitle) { voiceRaw = mode.rawValue }
                        }
                        tool("Show all first-time tips again") {
                            for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("featureIntro.") {
                                UserDefaults.standard.removeObject(forKey: key)
                            }
                            note = "Tips will show again"
                        }
                    }
                    section("Start again") {
                        tool("Watch the opening story again") {
                            game.devReplayIntroStory()
                            dismiss()
                        }
                        tool("Replay onboarding (keep my game)") {
                            game.devReplayOnboarding()
                            dismiss()
                        }
                        tool("New game (erase everything)") { confirmReset = true }
                    }
                    if let note {
                        Text(note).font(Theme.font(16, .bold)).foregroundStyle(Theme.mint)
                    }
                    Text("Only for testing. The passcode keeps it away from children.")
                        .font(Theme.font(14, .bold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.bottom, 30)
            }
        }
        .padding(28)
        .confirmationDialog("Erase everything and start a new game?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase and start again", role: .destructive) {
                game.reset()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Bubbles, Good Days, stars, plants and the Scrapbook will all be gone. This can't be undone.")
        }
    }

    /// Moves the Themes date to the theme's (next) day, so it's open now.
    private func jumpTo(_ theme: ThemeDay) {
        guard let first = theme.current(on: .now)?.first else { return }
        let today = Calendar.current.startOfDay(for: .now)
        game.themeDayShift = Calendar.current.dateComponents([.day], from: today, to: first).day ?? 0
        note = "Themes date moved to \(theme.name)"
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Theme.font(20)).foregroundStyle(.white)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 10)], alignment: .leading, spacing: 10) {
                content()
            }
        }
    }

    private func tool(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            SoundPlayer.shared.play(.sparkle, volume: 0.5)
            withAnimation { note = "Done: \(title)" }
        } label: {
            Text(title)
                .font(Theme.font(16, .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(Theme.sunshine))
        }
        .buttonStyle(.plain)
    }
}

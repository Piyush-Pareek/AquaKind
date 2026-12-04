import SwiftUI

/// Today's five missions, inside Aqua Care (there's no separate Missions
/// screen: missions are only caring jobs and food). All done = a Good Day.
/// Opened with the "Today" bubble at the top of Aqua Care's jobs.
struct TodayMissionsPanel: View {
    /// The child tapped "Go" on a mission.
    var onMission: (Mission) -> Void
    var onClose: () -> Void

    @Environment(GameState.self) private var game

    var body: some View {
        let missions = game.todayMissions()
        let done = missions.filter { game.isDone($0) }.count
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Today's jobs").font(Theme.font(30))
                Text("\(done) of \(missions.count) done")
                    .font(Theme.font(17, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Theme.cream))
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close today's jobs")
            }
            HStack(alignment: .top, spacing: 20) {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(missions) { mission in row(mission) }
                    }
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
                .frame(maxWidth: 600)
                .guideTarget("missionList")
                goodDayCard
                    .guideTarget("goodDayCard")
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(24)
        .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Theme.paleWater))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.outline))
    }

    private func row(_ mission: Mission) -> some View {
        let done = game.isDone(mission)
        return HStack(spacing: 16) {
            Image(systemName: done ? "checkmark.circle.fill" : mission.systemImage)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(done ? Theme.leaf : Theme.ink)
                .frame(width: 52, height: 52)
                .background(Circle().fill(done ? Theme.mint.opacity(0.5) : Theme.lemon))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
            VStack(alignment: .leading, spacing: 2) {
                Text(mission.title).font(Theme.font(22))
                Text(detail(mission)).font(Theme.font(15, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
            }
            Spacer()
            trailing(mission, done: done)
        }
        .padding(.horizontal, 18)
        .frame(height: 84)
        .chunkyCard(cornerRadius: 24, shadow: 5)
        .opacity(done ? 0.8 : 1)
    }

    private func detail(_ mission: Mission) -> String {
        let fish = game.fishInTank.count
        switch mission {
        case .breakfast, .dinner:
            return "\(fish) fish = \(fish) shakes"
        case .wipeGlass:
            return "\(game.today().smudges) smudges are back"
        case .cleanSand:
            return "Siphon up \(game.today().waste) waste dots"
        case .play:
            return "Tap the water \(GameRules.playTapsNeeded) times · \(min(game.playTapsToday(), GameRules.playTapsNeeded)) of \(GameRules.playTapsNeeded)"
        }
    }

    @ViewBuilder
    private func trailing(_ mission: Mission, done: Bool) -> some View {
        if done {
            Text("Done +\(mission.reward)").font(Theme.font(18)).foregroundStyle(Theme.leafDark)
        } else if let opens = opensLater(mission) {
            Text(opens)
                .font(Theme.font(16, .bold))
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(Capsule().fill(Theme.cream))
                .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.4), lineWidth: 2))
        } else {
            Button("Go") { onMission(mission) }.buttonStyle(.chunky)
        }
    }

    /// A meal that isn't open right now.
    private func opensLater(_ mission: Mission) -> String? {
        let meal: Meal? = switch mission {
        case .breakfast: .breakfast
        case .dinner: .dinner
        default: nil
        }
        guard let meal, game.currentMeal() != meal else { return nil }
        if meal == .dinner { return "Opens at \(GameRules.clockText(GameRules.dinnerStart))" }
        return "Missed today"
    }

    private var goodDayCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(Theme.sunshine)
            Text("All done = a Good Day").font(Theme.font(24))
            Text(goodDayText)
                .font(Theme.font(17, .bold))
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            Label("\(game.data.streak) day streak", systemImage: "flame.fill").font(Theme.font(18))
        }
        .padding(22)
        .frame(width: 320, alignment: .leading)
        .chunkyCard(cornerRadius: 28, shadow: 6)
    }

    private var goodDayText: String {
        if game.today().goodDay { return "Today is a Good Day! Come back tomorrow for more." }
        return "+\(GameRules.goodDayBonus) bonus stars, streak grows to \(game.data.streak + 1)"
    }
}

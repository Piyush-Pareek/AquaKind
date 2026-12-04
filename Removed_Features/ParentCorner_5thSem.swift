import SwiftUI

/// For grown-ups (behind a gate a child can't easily pass, as Apple asks for
/// kids' apps). Pick one small real-life job a day, check when the child
/// says it's done, and see the last 7 days. Everything stays on this iPad.
struct ParentCorner: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var unlocked = false
    @State private var newTitle = ""
    @State private var newEmoji = "⭐️"

    var body: some View {
        ZStack {
            Theme.cream.ignoresSafeArea()
            if unlocked {
                content
            } else {
                ParentGate(onPass: { withAnimation { unlocked = true } }, onCancel: { dismiss() })
            }
        }
        .foregroundStyle(Theme.ink)
        .statusBarHidden()
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("For grown-ups").font(Theme.font(34))
                    Text("Small real jobs build real habits. Set them; check them each day.")
                        .font(Theme.font(17, .bold))
                }
                Spacer()
                Button("Close") { dismiss() }.buttonStyle(.chunky)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    checkCard
                    jobPicker
                    weekReport
                    settings
                    privacyNote
                }
                .padding(.bottom, 30)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
    }

    // MARK: Today's check

    @ViewBuilder
    private var checkCard: some View {
        let today = game.today()
        let waiting = game.data.homeTasks.filter { today.tasksDone.contains($0.id) && !today.tasksConfirmed.contains($0.id) }
        if !waiting.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(game.childName) says these are done. Did they do them?").font(Theme.font(22))
                Text("“Yes” gives \(GameRules.jobApprovedReward) stars and a Scrapbook sticker; every \(GameRules.jobsPerTaara) approved jobs gives a Taara. “Not yet” takes nothing away.")
                    .font(Theme.font(15, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
                ForEach(waiting) { task in
                    HStack(spacing: 14) {
                        Text(task.emoji).font(.system(size: 34))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title).font(Theme.font(19, .bold))
                            if let feeling = today.jobFeelings[task.id] {
                                Text("\(game.childName) said it was \(feeling) \(feeling == "easy" ? "😀" : feeling == "tricky" ? "😅" : "🎉")")
                                    .font(Theme.font(14, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
                            }
                        }
                        Spacer()
                        Button("Not yet") { game.confirmTask(task.id, false) }.buttonStyle(.chunkySecondary)
                        Button("Yes, well done!") { game.confirmTask(task.id, true) }.buttonStyle(.chunky)
                    }
                }
            }
            .padding(20)
            .chunkyCard(cornerRadius: 26, shadow: 6)
        }
    }

    // MARK: Home jobs (up to 5, every day)

    private var jobPicker: some View {
        let tasks = game.data.homeTasks
        let full = tasks.count >= GameRules.maxHomeTasks
        return VStack(alignment: .leading, spacing: 12) {
            Text("Home jobs (\(tasks.count) of \(GameRules.maxHomeTasks))").font(Theme.font(24))
            Text("Small home chores every day (no study or homework), the same for boys and girls. Start with one or two, and add more as it becomes a habit. They earn the fish's praise and a Scrapbook sticker, not stars, so they stay about helping.")
                .font(Theme.font(15, .bold))
                .foregroundStyle(Theme.ink.opacity(0.75))

            // Today's list.
            if tasks.isEmpty {
                Text("No jobs yet. Pick one below or write your own.").font(Theme.font(17, .bold))
            }
            ForEach(tasks) { task in
                let today = game.today()
                HStack(spacing: 12) {
                    Text(task.emoji).font(.system(size: 30))
                    Text(task.title).font(Theme.font(18, .bold))
                    Spacer()
                    Text(today.tasksConfirmed.contains(task.id) ? "Checked today" : today.tasksDone.contains(task.id) ? "Waiting for you" : "Not done yet")
                        .font(Theme.font(14, .bold))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                    Button { game.removeHomeTask(task.id) } label: {
                        Image(systemName: "trash").font(.system(size: 18, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(task.title)")
                }
                .padding(.horizontal, 16)
                .frame(height: 58)
                .background(RoundedRectangle(cornerRadius: 16).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.ink, lineWidth: 2))
            }

            // Your own.
            HStack(spacing: 10) {
                Menu {
                    ForEach(Self.emojis, id: \.self) { e in Button(e) { newEmoji = e } }
                } label: {
                    Text(newEmoji)
                        .font(.system(size: 30))
                        .frame(width: 58, height: 52)
                        .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: 2))
                }
                TextField("Write your own job, e.g. Feed the birds", text: $newTitle)
                    .font(Theme.font(18, .bold))
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: 2))
                    .submitLabel(.done)
                    .onSubmit(addOwn)
                Button("Add", action: addOwn)
                    .buttonStyle(.chunky)
                    .disabled(full || newTitle.trimmingCharacters(in: .whitespaces).isEmpty || GameRules.looksLikeStudy(newTitle))
            }
            .frame(maxWidth: 760)
            if GameRules.looksLikeStudy(newTitle) {
                Text("Home jobs are small chores to help at home, not study or homework. Try something like \"Water the plants\".")
                    .font(Theme.font(15, .bold))
                    .foregroundStyle(Theme.alertRed)
            }

            Text("Or pick a ready-made one").font(Theme.font(17, .bold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 12)], spacing: 12) {
                ForEach(HomeJob.allCases) { job in
                    let added = tasks.contains { $0.title == job.title }
                    Button { game.addHomeTask(title: job.title, emoji: job.emoji) } label: {
                        HStack(spacing: 10) {
                            Text(job.emoji).font(.system(size: 30))
                            Text(job.title).font(Theme.font(16, .bold)).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: added ? "checkmark" : "plus").font(.system(size: 16, weight: .bold))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 64)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(added ? Theme.mint.opacity(0.6) : .white))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.ink, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(added || full)
                }
            }
            if full {
                Text("That's 5 jobs: plenty for one day!").font(Theme.font(15, .bold)).foregroundStyle(Theme.leafDark)
            }
        }
    }

    private static let emojis = ["⭐️", "🧹", "🪥", "🐦", "🐶", "🌱", "📖", "🧺", "🍎", "🛁", "🗑️", "💧"]

    private func addOwn() {
        if game.addHomeTask(title: newTitle, emoji: newEmoji) {
            newTitle = ""
        }
    }

    // MARK: The last 7 days

    private var weekReport: some View {
        let week = game.lastWeek()
        let goodDays = week.filter(\.goodDay).count
        let jobs = week.map(\.tasksConfirmed).reduce(0, +)
        let missions = week.map(\.missionsDone).reduce(0, +)
        return VStack(alignment: .leading, spacing: 12) {
            Text("The last 7 days").font(Theme.font(24))
            HStack(spacing: 14) {
                stat("\(goodDays)", "Good Days")
                stat("\(missions)", "missions done")
                stat("\(jobs)", "home jobs checked")
                stat("\(game.data.streak)", "day streak")
            }
            HStack(spacing: 8) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                    VStack(spacing: 4) {
                        Text(day.day.formatted(.dateTime.weekday(.abbreviated))).font(Theme.font(13, .bold))
                        Image(systemName: day.goodDay ? "sun.max.fill" : "circle.dotted")
                            .foregroundStyle(day.goodDay ? Theme.sunshine : Theme.ink.opacity(0.4))
                            .font(.system(size: 22, weight: .bold))
                        Text("\(day.missionsDone)/5").font(Theme.font(12, .bold))
                        Text("🏠 \(day.tasksConfirmed)/\(day.tasks)").font(Theme.font(12, .bold))
                            .foregroundStyle(day.tasksConfirmed > 0 ? Theme.leafDark : Theme.ink.opacity(0.5))
                    }
                    .frame(width: 70, height: 110)
                    .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink.opacity(0.3), lineWidth: 1.5))
                }
            }
            ShareLink(item: summaryText) {
                Label("Copy this week's numbers", systemImage: "doc.on.doc")
                    .font(Theme.font(16, .bold))
            }
            .buttonStyle(.chunkySecondary)
        }
    }

    /// Plain numbers for the family (or the pilot study), no names or photos.
    private var summaryText: String {
        let week = game.lastWeek()
        var lines = ["AquaKind – last 7 days"]
        for day in week {
            lines.append("\(day.day.formatted(date: .numeric, time: .omitted)): missions \(day.missionsDone)/5, "
                         + "Good Day \(day.goodDay ? "yes" : "no"), home jobs checked \(day.tasksConfirmed) of \(day.tasks)")
        }
        lines.append("Streak \(game.data.streak), best \(game.data.bestStreak), Good Days total \(game.data.goodDays)")
        return lines.joined(separator: "\n")
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.font(28))
            Text(label).font(Theme.font(13, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
        }
        .frame(width: 150, height: 80)
        .background(RoundedRectangle(cornerRadius: 18).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.ink, lineWidth: 2))
    }

    // MARK: Settings

    private var settings: some View {
        @Bindable var sound = SoundPlayer.shared
        return VStack(alignment: .leading, spacing: 12) {
            Text("Settings").font(Theme.font(24))
            Toggle("Music", isOn: $sound.musicOn).font(Theme.font(18, .bold)).frame(maxWidth: 360)
            Toggle("Sounds", isOn: $sound.soundsOn).font(Theme.font(18, .bold)).frame(maxWidth: 360)
            Toggle("Reminders from the fish (meals, home job, bedtime)", isOn: Binding(
                get: { game.data.fishReminders },
                set: { on in
                    game.setFishReminders(on)
                    Task { await FishReminders.refresh(game) }
                }))
                .font(Theme.font(18, .bold)).frame(maxWidth: 560)
            Text("Bedtime (dinner is open until then; the tank sleeps after)").font(Theme.font(16, .bold))
            HStack(spacing: 10) {
                ForEach(GameRules.bedtimes, id: \.self) { minute in
                    let selected = game.data.bedtime == minute
                    Button { game.setBedtime(minute) } label: {
                        Text(GameRules.clockText(minute))
                            .font(Theme.font(17, .bold))
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(Capsule().fill(selected ? Theme.sunshine : .white))
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var privacyNote: some View {
        Label("No accounts, no ads, no internet. Drawings, photos and voices stay on this iPad. Speech is understood on the iPad itself and never recorded.",
              systemImage: "lock.shield.fill")
            .font(Theme.font(15, .bold))
            .foregroundStyle(Theme.ink.opacity(0.8))
    }
}

/// A question for grown-ups: a sum written in words, typed as a number.
struct ParentGate: View {
    var onPass: () -> Void
    var onCancel: () -> Void

    @State private var a = Int.random(in: 12...19)
    @State private var b = Int.random(in: 3...9)
    @State private var answer = ""
    @State private var wrong = false

    private static let words = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
                                "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill").font(.system(size: 44, weight: .bold))
            Text("Grown-ups only").font(Theme.font(32))
            Text("What is \(Self.words[a]) times \(Self.words[b])?").font(Theme.font(22, .bold))
            Text(answer.isEmpty ? " " : answer)
                .font(Theme.font(34))
                .frame(width: 200, height: 60)
                .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(wrong ? Theme.alertRed : Theme.ink, lineWidth: 3))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(72), spacing: 10), count: 3), spacing: 10) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "OK"], id: \.self) { key in
                    Button { press(key) } label: {
                        Text(key)
                            .font(Theme.font(24))
                            .frame(width: 72, height: 58)
                            .background(RoundedRectangle(cornerRadius: 14).fill(key == "OK" ? Theme.sunshine : .white))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
            Button("Back to the tank", action: onCancel).buttonStyle(.chunkySecondary)
        }
        .padding(30)
    }

    private func press(_ key: String) {
        wrong = false
        switch key {
        case "⌫": if !answer.isEmpty { answer.removeLast() }
        case "OK":
            if Int(answer) == a * b {
                onPass()
            } else {
                wrong = true
                answer = ""
                a = Int.random(in: 12...19)
                b = Int.random(in: 3...9)
            }
        default: if answer.count < 4 { answer += key }
        }
    }
}

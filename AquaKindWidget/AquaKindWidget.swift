import SwiftUI
import WidgetKit

// The AquaKind Home Screen widget: your fish, what it would say right now
// (breakfast? dinner? shall we do the home job together?), your Good Days and
// today's home jobs. Tap it to open the tank.
//
// Goes in the widget extension target, together with
// AquaKind/Shared/AquaWidgetData.swift (tick that file for both targets).

nonisolated struct FishEntry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot
    let fish: UIImage?
}

nonisolated struct FishProvider: TimelineProvider {
    func placeholder(in context: Context) -> FishEntry {
        FishEntry(date: .now, snap: .preview, fish: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (FishEntry) -> Void) {
        completion(entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FishEntry>) -> Void) {
        // The fish's mood changes with the time of day, so plan the next 12 hours.
        let now = Date.now
        let entries = (0..<24).map { entry(at: now.addingTimeInterval(Double($0) * 30 * 60)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(at date: Date) -> FishEntry {
        let image = AquaShared.fishImageURL.flatMap { UIImage(contentsOfFile: $0.path) }
        return FishEntry(date: date, snap: WidgetSnapshot.load() ?? .preview, fish: image)
    }
}

struct FishWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FishEntry

    private let ink = Color(red: 0.04, green: 0.22, blue: 0.33)
    private var mood: (emoji: String, line: String) { entry.snap.mood(at: entry.date) }

    var body: some View {
        switch family {
        case .systemSmall: small
        case .systemLarge: large
        default: medium
        }
    }

    private var fishPicture: some View {
        Group {
            if let fish = entry.fish {
                Image(uiImage: fish).resizable().scaledToFit()
            } else {
                Text("🐠").font(.system(size: 60))
            }
        }
    }

    private var small: some View {
        VStack(spacing: 4) {
            HStack {
                Text(entry.snap.fishName).font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Text(mood.emoji).font(.title3)
            }
            fishPicture.frame(maxHeight: 70)
            Text(mood.line)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(ink)
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(spacing: 4) {
                fishPicture.frame(width: 120, height: 90)
                Text(entry.snap.fishName).font(.system(.headline, design: .rounded, weight: .heavy))
            }
            VStack(alignment: .leading, spacing: 8) {
                bubble
                goodDays
                if let job = entry.snap.jobsToday(entry.date).first {
                    jobRow(job)
                }
            }
        }
        .foregroundStyle(ink)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                fishPicture.frame(width: 150, height: 110)
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(entry.snap.childName)'s \(entry.snap.fishName)").font(.system(.title3, design: .rounded, weight: .heavy))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    goodDays
                    Text("Missions today: \(entry.snap.isToday(entry.date) ? entry.snap.missionsDone : 0) / 5")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                }
            }
            bubble
            if entry.snap.parentMode == true {
                Text("Home jobs").font(.system(.headline, design: .rounded, weight: .heavy))
                let jobs = entry.snap.jobsToday(entry.date)
                if jobs.isEmpty {
                    Text("A grown-up can add home jobs in the Parent corner.").font(.system(.subheadline, design: .rounded))
                }
                ForEach(jobs.prefix(4), id: \.self) { jobRow($0) }
            } else {
                Text("Meals today").font(.system(.headline, design: .rounded, weight: .heavy))
                let today = entry.snap.isToday(entry.date)
                mealRow("🍳 Breakfast", done: today && entry.snap.breakfastDone)
                mealRow("🍲 Dinner", done: today && entry.snap.dinnerDone)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(ink)
    }

    private var bubble: some View {
        HStack(spacing: 8) {
            Text(mood.emoji)
            Text(mood.line).font(.system(.subheadline, design: .rounded, weight: .bold)).lineLimit(2).minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.9)))
    }

    private var goodDays: some View {
        let s = entry.snap
        return VStack(alignment: .leading, spacing: 4) {
            Text("⭐️ \(s.goodDays) Good Days · Chapter \(s.chapter)").font(.system(.subheadline, design: .rounded, weight: .heavy))
                .lineLimit(1).minimumScaleFactor(0.6)
            if let next = s.nextChapterAt {
                ProgressView(value: Double(s.goodDays), total: Double(max(1, next)))
                    .tint(Color(red: 1, green: 0.79, blue: 0.24))
            }
        }
    }

    private func mealRow(_ title: String, done: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
            Text(title).font(.system(.subheadline, design: .rounded, weight: .bold)).lineLimit(1)
        }
    }

    private func jobRow(_ job: WidgetSnapshot.Job) -> some View {
        HStack(spacing: 6) {
            Image(systemName: job.checked ? "star.circle.fill" : job.done ? "checkmark.circle.fill" : "circle")
            Text("\(job.emoji) \(job.title)").font(.system(.subheadline, design: .rounded, weight: .bold)).lineLimit(1)
        }
    }
}

struct AquaKindFishWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: AquaShared.widgetKind, provider: FishProvider()) { entry in
            FishWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.62, green: 0.89, blue: 0.95), Color(red: 0.36, green: 0.78, blue: 0.88)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("My fish")
        .description("See how your fish is, your Good Days and today's home job.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct AquaKindWidgetBundle: WidgetBundle {
    var body: some Widget {
        AquaKindFishWidget()
    }
}

#Preview(as: .systemMedium) {
    AquaKindFishWidget()
} timeline: {
    FishEntry(date: .now, snap: .preview, fish: nil)
}

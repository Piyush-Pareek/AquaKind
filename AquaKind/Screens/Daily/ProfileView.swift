import SwiftUI

/// The child's profile: how the story is going, and the music. Prototype: 2-Daily-14-profile.
struct ProfileView: View {
    @Environment(GameState.self) private var game
    @State private var showDev = false
    /// 🐠 My Aquariums (the swipe window), and whether one was just opened.
    @State private var showAquariums = false
    @State private var openedAquarium = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        DailyScaffold(title: game.childName, subtitle: "Day \(game.dayNumber()) with \(game.bubbles?.name ?? "Bubbles")") {
            ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 14) {
                    stat("\(game.dayNumber())", "Days together")
                    stat("\(game.data.goodDays)", "Good Days")
                    stat("\(game.data.bestStreak)", "Best streak")
                    stat("Size \(game.data.tankLook.sizeLevel + 1)", "My aquarium")
                }

                // Every aquarium: slide between them, ✓ to open one.
                if GameRules.themesOn {
                    GlossyPillButton(title: "🐠  My Aquariums", tint: Color(hex: 0x4FC3D9), height: 72) {
                        showAquariums = true
                    }
                    .accessibilityHint("Slide between all your aquariums and open one")
                    .guideTarget("myAquariums")
                }

                tankSizeCard
                    .guideTarget("tankSize")

                // (Fish friends removed from Profile: the fish are in My things.)

                musicPicker

                HStack(spacing: 14) {
                    soundToggle
                    remindersToggle
                }
            }
            .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
        }
        .fullScreenCover(isPresented: $showDev) { DevPanel() }
        // Opening an aquarium goes straight back to Home, where it now is.
        .fullScreenCover(isPresented: $showAquariums, onDismiss: {
            if openedAquarium { dismiss() }
        }) {
            MyAquariumsView { openedAquarium = true }
        }
        .overlay(alignment: .bottomTrailing) {
            // For the team: testing tools behind the passcode.
            Button { showDev = true } label: {
                Label("Dev", systemImage: "hammer.fill")
                    .font(Theme.font(14, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.6))
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Capsule().fill(Theme.cream.opacity(0.7)))
            }
            .buttonStyle(.plain)
            .padding(24)
            .accessibilityLabel("Developer mode")
        }
    }

    /// A bigger aquarium: five sizes. Once this aquarium is full, the next
    /// size can be bought with stars (each one is longer and holds 10 more things).
    @ViewBuilder
    private var tankSizeCard: some View {
        let look = game.data.tankLook
        if !look.isOldTank {
            let level = look.sizeLevel
            let used = game.spaceUsed, total = game.spaceTotal
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("My aquarium size").font(Theme.font(24))
                    // Ten sizes, the ones you have filled in.
                    HStack(spacing: 6) {
                        ForEach(0...TankLook.maxSize, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(i <= level ? Theme.waterDeep : Theme.cream)
                                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Theme.ink, lineWidth: 2))
                                .frame(width: 18 + CGFloat(i) * 3, height: 24)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Size \(level + 1) of \(TankLook.maxSize + 1)")
                    Text("\(min(used, total)) of \(total) things in it")
                        .font(Theme.font(16, .bold))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                }
                Spacer(minLength: 0)
                if let cost = look.nextSizeCost {
                    // Stars are only for this: a bigger aquarium, with room for 10 more.
                    VStack(alignment: .trailing, spacing: 6) {
                        Button {
                            if game.makeTankBigger() { SoundPlayer.shared.play(.yay, volume: 0.7) }
                        } label: {
                            Label(game.data.stars >= cost ? "Make it bigger · \(cost) ⭐" : "Need \(cost) ⭐", systemImage: "arrow.left.and.right")
                        }
                        .buttonStyle(.chunky)
                        .disabled(game.data.stars < cost)
                        Text(game.data.stars >= cost ? "Room for 10 more things!"
                             : "\(cost - game.data.stars) more stars: care for your fish and make things!")
                            .font(Theme.font(15, .bold))
                            .foregroundStyle(Theme.ink.opacity(0.7))
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 260, alignment: .trailing)
                    }
                } else {
                    Text("The biggest aquarium! 🎉").font(Theme.font(19, .heavy))
                }
            }
            .padding(22)
            .frame(maxWidth: 900, alignment: .leading)
            .chunkyCard(cornerRadius: 28, shadow: 6)
        }
    }

    /// The fish's gentle reminders (breakfast, dinner, bedtime).
    private var remindersToggle: some View {
        Toggle(isOn: Binding(get: { game.data.fishReminders },
                             set: { on in
                                 game.setFishReminders(on)
                                 Task { await FishReminders.refresh(game) }
                             })) {
            Label("Fish reminders", systemImage: "bell.fill")
        }
        .font(Theme.font(18, .bold))
        .padding(.horizontal, 18)
        .frame(width: 300, height: 60)
        .background(Capsule().fill(Theme.cream))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
    }

    /// Pick the music: a tune that changes with the time of day, or any one tune.
    private var musicPicker: some View {
        @Bindable var sound = SoundPlayer.shared
        return VStack(alignment: .leading, spacing: 12) {
            Text("Music").font(Theme.font(24))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                musicChip(title: "By the time of day", symbol: "clock.fill", selected: sound.chosen == nil) {
                    sound.chosen = nil
                }
                ForEach(SoundPlayer.Track.allCases) { track in
                    musicChip(title: track.title, symbol: track.symbol, selected: sound.chosen == track) {
                        if !sound.musicOn { sound.musicOn = true }
                        sound.chosen = track
                    }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: 900, alignment: .leading)
        .chunkyCard(cornerRadius: 28, shadow: 6)
    }

    private func musicChip(title: String, symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: selected ? "speaker.wave.2.fill" : symbol)
                    .font(.system(size: 18, weight: .bold))
                    .symbolEffect(.variableColor.iterative, isActive: selected)
                Text(title).font(Theme.font(16, .bold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(selected ? Theme.sunshine : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: selected ? 3 : 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var soundToggle: some View {
        @Bindable var sound = SoundPlayer.shared
        return HStack(spacing: 10) {
            Toggle(isOn: $sound.musicOn) { Label("Music", systemImage: "music.note") }
            Toggle(isOn: $sound.soundsOn) { Label("Sounds", systemImage: "speaker.wave.2.fill") }
        }
        .font(Theme.font(18, .bold))
        .padding(.horizontal, 18)
        .frame(width: 420, height: 60)
        .chunkyCard(cornerRadius: 22, shadow: 5)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.font(28)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.font(15, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
        }
        .padding(.horizontal, 10)
        .frame(width: 200, height: 96)
        .chunkyCard(cornerRadius: 22, shadow: 5)
    }
}

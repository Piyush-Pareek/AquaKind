import SwiftUI

/// After the very first meal (the end of Day 1's first steps): the guide
/// shows every button on the home screen, one at a time. The rest of the
/// screen goes dim, the button glows, a hand points at it and the guide
/// says what it's for. "Next" moves on; the last one says "Let's play!".
struct HomeTour: View {
    /// Screen frames of the buttons, by `guideTarget` name.
    var targets: [String: CGRect]
    var onDone: () -> Void

    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    @AppStorage(GuideSettings.voice) private var voiceRaw = GuideVoiceMode.recorded.rawValue
    @State private var index = 0
    @State private var talkingUntil = Date.now

    private var guide: GuideKind { GuideKind(rawValue: guideRaw) ?? .turtle }

    private struct Stop {
        let target: String?
        let line: GuideLine
    }

    /// Only the buttons that are on screen are shown (the layouts differ).
    private var stops: [Stop] {
        // Short, simple lines a 6-year-old understands: what the button is,
        // and what you do with it. One idea each.
        let all: [Stop] = [
            Stop(target: nil, line: GuideLine(id: "tour2_start", text: "Yum! Bubbles is full and happy. Let me show you your buttons!")),
            Stop(target: "care", line: GuideLine(id: "tour2_care", text: "This is Aqua Care. Feed Bubbles, clean the tank, and see what to do today.")),
            Stop(target: "things", line: GuideLine(id: "tour2_things", text: "This is My Creations. Everything you made is here: fish, plants and toys.")),
            Stop(target: "themes", line: GuideLine(id: "tour2_themes", text: "This is Themes: festivals and special days! It opens when your aquarium has 3 fish, 2 plants and 2 decorations.")),
            Stop(target: "aquaArt", line: GuideLine(id: "tour2_art", text: "This is Aqua Art. Draw new fish, plants and toys for your tank!")),
            Stop(target: "scrapbook", line: GuideLine(id: "tour2_scrapbook", text: "This is your Scrapbook. It keeps your photos and stickers.")),
            Stop(target: "playFan", line: GuideLine(id: "tour2_play", text: "This is Play. Call your fish, blow bubbles, and more!")),
            Stop(target: "exploreFan", line: GuideLine(id: "tour2_explore", text: "This is Explore. Take a photo, dive into your tank, and go on adventures!")),
            Stop(target: "watch", line: GuideLine(id: "tour2_watch", text: "This is the eye. Tap it to hide the buttons and just watch your fish.")),
            Stop(target: "profile", line: GuideLine(id: "tour2_profile", text: "This is you! Tap it to see your aquariums.")),
            Stop(target: nil, line: GuideLine(id: "tour2_end", text: "That's it! Now let's see today's jobs in Aqua Care.")),
        ]
        return all.filter { $0.target == nil || targets[$0.target!] != nil }
    }

    var body: some View {
        let list = stops
        let stop = list[min(index, list.count - 1)]
        let rect = stop.target.flatMap { targets[$0] }
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let s = geo.size.designScale
                ZStack(alignment: .topLeading) {
                    // Dim everything except the button being shown.
                    Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.62)))
                        if let rect {
                            context.blendMode = .destinationOut
                            let hole = rect.insetBy(dx: -14, dy: -14)
                            context.fill(Path(roundedRect: hole, cornerRadius: min(hole.width, hole.height) / 2), with: .color(.black))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(perform: next)

                    if let rect {
                        RoundedRectangle(cornerRadius: min(rect.width, rect.height) / 2 + 14)
                            .stroke(Theme.sunshine, lineWidth: 5)
                            .frame(width: rect.width + 28 + CGFloat(sin(t * 4)) * 5, height: rect.height + 28 + CGFloat(sin(t * 4)) * 5)
                            .position(x: rect.midX, y: rect.midY)
                            .allowsHitTesting(false)
                        hand(for: rect, in: geo.size, time: t)
                    }

                    // The guide, away from the button being shown.
                    let low = (rect?.midY ?? 0) < geo.size.height * 0.6
                    VStack(alignment: .leading, spacing: 10) {
                        GuideSpeaker(kind: guide, text: stop.line.text, time: t,
                                     talking: timeline.date < talkingUntil, size: 130 * s, fontSize: 21 * s)
                            .frame(width: 680 * s, alignment: .leading)
                        HStack(spacing: 10) {
                            Text("\(index + 1) of \(list.count)")
                                .font(Theme.font(15, .bold))
                                .foregroundStyle(.white)
                            Button(index >= list.count - 1 ? "Aqua Care ▸" : "Next ▸", action: next)
                                .buttonStyle(.chunky)
                        }
                        .padding(.leading, 140 * s)
                    }
                    .position(x: geo.size.width / 2, y: low ? geo.size.height - 150 * s : 190 * s)
                    .animation(.spring(duration: 0.35), value: index)
                }
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .onChange(of: index, initial: true) { _, _ in speak() }
        .onDisappear { GuideVoice.shared.stop() }
    }

    /// The pointing hand, on whichever side of the button has room.
    @ViewBuilder
    private func hand(for rect: CGRect, in size: CGSize, time t: Double) -> some View {
        if rect.midX > size.width * 0.75 {
            PointingHand(direction: .right, size: 56, time: t).position(x: rect.minX - 60, y: rect.midY)
        } else if rect.midX < size.width * 0.25 {
            PointingHand(direction: .left, size: 56, time: t).position(x: rect.maxX + 60, y: rect.midY)
        } else if rect.midY > size.height * 0.5 {
            PointingHand(direction: .down, size: 56, time: t).position(x: rect.midX, y: rect.minY - 56)
        } else {
            PointingHand(direction: .up, size: 56, time: t).position(x: rect.midX, y: rect.maxY + 56)
        }
    }

    private func next() {
        if index >= stops.count - 1 {
            GuideVoice.shared.stop()
            onDone()
        } else {
            SoundPlayer.shared.play(.bubble, volume: 0.4)
            index += 1
        }
    }

    private func speak() {
        let list = stops
        guard index < list.count else { return }
        let mode = GuideVoiceMode(rawValue: voiceRaw) ?? .recorded
        let duration = GuideVoice.shared.say(list[index].line, guide: guide, mode: mode)
        talkingUntil = .now.addingTimeInterval(mode == .bubbles ? 1.2 : max(0.5, duration - 0.3))
    }
}

import SwiftUI

/// What the child just drew, cut out and ready.
struct MadeCreation {
    var cutout: CreatureCutout
    var png: Data

    var aspect: Double { Double(cutout.aspect) }

    /// Turns it round (a fish should swim nose first).
    mutating func flip() {
        cutout = CreatureCutout(image: CreatureCutout.mirrored(cutout.image),
                                silhouette: CreatureCutout.mirrored(cutout.silhouette),
                                thickness: Array(cutout.thickness.reversed()))
        png = cutout.pngData ?? png
    }
}

/// Friendly names, ready to go (the child can change them).
enum FishNames {
    static let all = ["Sunny", "Golu", "Pari", "Chiku", "Tara", "Neela", "Laddoo", "Bijli", "Coco", "Jalebi",
                      "Motu", "Chotu", "Pista", "Kaju", "Mango", "Toffee", "Zippy", "Gulab", "Rasgulla", "Bubbly",
                      "Moti", "Jugnu", "Champ", "Lollipop", "Sitara", "Pappu", "Barfi", "Chutki", "Rocket", "Noodle"]

    /// `pool`: a theme aquarium's own names (Twinkle, Jingle… for Christmas).
    static func random(avoiding taken: Set<String>, not current: String? = nil, pool: [String]? = nil) -> String {
        let names = pool.flatMap { $0.isEmpty ? nil : $0 } ?? all
        let free = names.filter { !taken.contains($0) && $0 != current }
        return free.randomElement() ?? names.filter { $0 != current }.randomElement() ?? "Friend"
    }
}

/// "You made a fish!": a warm, sparkly moment instead of a form. The name is
/// already there (✏️ to change it, 🎲 for another), ↔ turns it round, and
/// one big button sends it into the tank.
struct MadeItView: View {
    let category: ArtCategory
    @Binding var creation: MadeCreation
    /// Editing a fish made before: it keeps its name and its face.
    var startName: String? = nil
    var startFace: FishFace? = nil
    /// Plants and decorations: where it starts in the tank (the child then
    /// places it by hand, in the tank itself).
    var startRow: TankRow? = nil
    /// How big it was made before (editing), 1 = normal.
    var startSize: Double? = nil
    /// Back to the drawing.
    var onBack: () -> Void
    /// Into the tank, with the name and face.
    var onDone: (_ name: String, _ face: FishFace?, _ row: TankRow, _ size: Double) -> Void

    @Environment(GameState.self) private var game
    @State private var name = ""
    @State private var editingName = false
    @FocusState private var nameFocused: Bool
    @State private var face = FishFace()
    /// Eyes and mouth are separate: each can be on or off.
    @State private var row = TankRow.middle
    /// How big it will be in the tank (0.5…2): the − / + slider.
    @State private var sizeScale = 1.0
    @State private var eyesOn = true
    @State private var mouthOn = true
    /// A finger is on an eye or the mouth: the picture holds still.
    @State private var settingFace = false
    @State private var shown = false
    @State private var start = Date.now
    /// A theme aquarium: praise for the *idea*, not the neatness
    /// (docs/Theme_Christmas.md §9), said once for something new.
    @State private var praise: String?
    @State private var praiseVoice = ThemeNarrator()
    private static let praises = ["What an idea!", "I've never seen one like that!", "That's one of a kind!",
                                  "Nobody else could have made that!", "What a clever idea!"]

    private var isFish: Bool { category == .fish }
    /// Names already used in the tank (fish, plants and decorations).
    /// A theme aquarium's own names (nil = the usual names).
    private var themeNames: [String]? { game.activeTheme?.creative?.names }
    private var takenNames: Set<String> {
        Set(game.data.fish.map(\.name) + game.data.art.compactMap(\.name))
    }

    /// The face as it will be saved: only the parts that are switched on.
    private var chosenFace: FishFace? {
        guard isFish else { return nil }
        let parts = face.parts.filter { ($0.kind == .eye && eyesOn) || ($0.kind == .mouth && mouthOn) }
        return parts.isEmpty ? nil : FishFace(parts: parts)
    }

    /// Enough for a spooky many-eyed monster, not so many they cover the fish.
    private static let maxEyes = 8

    /// Eyes showing on the fish now.
    private var eyeCount: Int { eyesOn ? face.parts.filter { $0.kind == .eye }.count : 0 }

    /// One more eye. If the eyes were off, the first tap just brings them back.
    private func addEye() {
        let eyes = face.parts.filter { $0.kind == .eye }
        if !eyesOn {
            eyesOn = true
            if !eyes.isEmpty { return }
        }
        guard let last = eyes.last else {
            // No eye at all yet: one where a fish has it.
            face.parts += FishFace.suggested(for: creation.cutout).parts.filter { $0.kind == .eye }
            if !face.parts.contains(where: { $0.kind == .eye }) {
                face.parts.append(FishFace.Part(kind: .eye, x: 0.75, y: 0.4, size: 0.16))
            }
            return
        }
        // Just behind the newest eye (pictures face right); if that runs off
        // the picture, just below it instead. The child drags it from there.
        let step = last.size * 0.9 / max(0.3, creation.aspect)
        var x = last.x - step
        var y = last.y
        if x < 0.05 {
            x = last.x
            y = last.y + last.size * 0.9
            if y > 0.95 { y = max(0.05, last.y - last.size * 0.9) }
        }
        face.parts.append(FishFace.Part(kind: .eye, x: min(0.97, max(0.03, x)), y: min(0.97, max(0.03, y)), size: last.size))
    }

    /// Takes the newest eye off. The last one is only switched off (Eyes brings it back).
    private func removeEye() {
        let eyes = face.parts.filter { $0.kind == .eye }
        if eyes.count > 1, let last = eyes.last {
            face.parts.removeAll { $0.id == last.id }
        } else {
            eyesOn = false
        }
    }

    private var headline: String {
        switch category {
        case .fish: "You made a fish!"
        case .plant: "You made a plant!"
        case .decor: "You made something new!"
        }
    }

    var body: some View {
        ZStack {
            background
            VStack(spacing: 18) {
                Text(headline)
                    .font(Theme.font(44, .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: Color(hex: 0xC2410C).opacity(0.6), radius: 0, y: 3)
                    .scaleEffect(shown ? 1 : 0.6)
                if let praise {
                    Text(praise)
                        .font(Theme.font(24, .heavy))
                        .foregroundStyle(Color(hex: 0x7A2E0E))
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(Capsule().fill(.white.opacity(0.85)))
                        .transition(.scale.combined(with: .opacity))
                }
                artwork
                    .frame(maxHeight: .infinity)
                if isFish {
                    if eyesOn || mouthOn {
                        Text("Drag the eyes or the smile to move them. Pinch one to resize it. Tap Eyes for one more eye!")
                            .font(Theme.font(16, .bold))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    nameRow
                        .guideTarget("madeName")
                }
                sizeRow
                    .guideTarget("madeSize")
                buttons
            }
            .padding(.vertical, 36)
            .padding(.horizontal, 40)
        }
        .overlay(alignment: .topTrailing) {
            GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 52, label: "Back to the drawing",
                               action: onBack)
                .padding(20)
        }
        .statusBarHidden()
        .onAppear {
            name = startName ?? FishNames.random(avoiding: takenNames, pool: themeNames)
            // Tall plants suit the back; everything else the middle (the child can change it).
            row = startRow ?? (category == .plant && creation.aspect < 0.9 ? .back : .middle)
            if let startFace {
                face = startFace
                eyesOn = startFace.parts.contains { $0.kind == .eye }
                mouthOn = startFace.parts.contains { $0.kind == .mouth }
                // Bring back what was switched off, ready to switch on again.
                let suggested = FishFace.suggested(for: creation.cutout)
                if !eyesOn { face.parts += suggested.parts.filter { $0.kind == .eye } }
                if !mouthOn { face.parts += suggested.parts.filter { $0.kind == .mouth } }
            } else {
                face = FishFace.suggested(for: creation.cutout)
                // Fish get eyes and a smile straight away; plants and
                // decorations can have them too, with a tap.
                eyesOn = true
                mouthOn = true
            }
            sizeScale = startSize ?? 1
            withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) { shown = true }
            // Something new in a theme aquarium: praise the idea (once, not when editing).
            if game.activeTheme?.creative != nil, startName == nil, startRow == nil, praise == nil,
               let line = Self.praises.randomElement() {
                Task {
                    try? await Task.sleep(for: .seconds(0.6))
                    withAnimation(.spring(duration: 0.4)) { praise = line }
                    praiseVoice.say(line)
                }
            }
        }
        .onDisappear { praiseVoice.stop() }
        // The first time: what each part does (name and dice, eyes, size, go).
        .featureIntro(isFish ? .madeIt : .madeItThing)
        .sensoryFeedback(.success, trigger: shown)
    }

    // MARK: Pieces

    /// Warm light with slow sun rays.
    private var background: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            ZStack {
                RadialGradient(colors: [Color(hex: 0xFFE27A), Color(hex: 0xFFB347), Color(hex: 0xF97316)],
                               center: .center, startRadius: 40, endRadius: 900)
                Canvas { context, size in
                    let c = CGPoint(x: size.width / 2, y: size.height * 0.48)
                    let r = max(size.width, size.height)
                    for i in 0..<16 {
                        let a = Double(i) / 16 * 2 * .pi + t * 0.08
                        var wedge = Path()
                        wedge.move(to: c)
                        wedge.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
                        wedge.addLine(to: CGPoint(x: c.x + cos(a + 0.18) * r, y: c.y + sin(a + 0.18) * r))
                        wedge.closeSubpath()
                        context.fill(wedge, with: .color(.white.opacity(0.1)))
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    /// The creation, gently bobbing, with sparkles round it.
    private var artwork: some View {
        GeometryReader { geo in
            let h = min(geo.size.height * 0.92, geo.size.width * 0.6 / creation.aspect)
            let size = CGSize(width: h * creation.aspect, height: h)
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(start)
                ZStack {
                    sparkles(t: t, around: size)
                    if let image = ArtImageCache.image(creation.png) {
                        image
                            .resizable()
                            .interpolation(.high)
                            .frame(width: size.width, height: size.height)
                            .overlay {
                                // Drag an eye or the mouth to move it; pinch it to resize it.
                                if isFish && (eyesOn || mouthOn) {
                                    EditableFaceView(face: $face, size: size, time: t,
                                                     shows: { ($0.kind == .eye && eyesOn) || ($0.kind == .mouth && mouthOn) },
                                                     onTouching: { settingFace = $0 })
                                }
                            }
                            .shadow(color: .black.opacity(0.18), radius: 10, y: 10)
                            // Gently bobbing, but still while the face is being set.
                            .rotationEffect(.degrees(isFish && !settingFace ? sin(t * 1.6) * 3 : 0))
                            .offset(y: settingFace ? 0 : sin(t * 1.3) * 8)
                    }
                }
                // In step with the tank: twice as big here is twice as big there
                // (it used to change only a little here, so the child couldn't
                // tell the slider did anything). The biggest fills the space.
                .scaleEffect((shown ? 1 : 0.3) * max(0.3, 0.5 * sizeScale))
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
    }

    private func sparkles(t: Double, around size: CGSize) -> some View {
        ZStack {
            ForEach(0..<9, id: \.self) { i in
                let a = Double(i) / 9 * 2 * .pi + t * 0.4
                let pulse = 0.6 + 0.4 * sin(t * 3 + Double(i))
                Image(systemName: "sparkle")
                    .font(.system(size: 22 + CGFloat(i % 3) * 8, weight: .bold))
                    .foregroundStyle(.white)
                    .opacity(pulse)
                    .offset(x: cos(a) * (size.width / 2 + 40), y: sin(a) * (size.height / 2 + 30))
            }
        }
    }

    private var sizeWord: String {
        switch sizeScale {
        case ..<0.7: "Tiny"
        case ..<0.9: "Small"
        case ..<1.15: "Normal"
        case ..<1.6: "Big"
        default: "Giant!"
        }
    }

    /// How big it is in the tank: smaller ↔ bigger (the picture grows and shrinks too).
    private var sizeRow: some View {
        HStack(spacing: 14) {
            GlossyCircleButton(symbol: "minus", tint: Theme.sky, size: 46, label: "Smaller") {
                withAnimation(.spring(duration: 0.3)) { sizeScale = max(0.5, sizeScale - 0.25) }
            }
            Image(systemName: isFish ? "fish.fill" : "leaf.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            Slider(value: $sizeScale, in: 0.5...2)
                .tint(.white)
                .frame(width: 260)
                .accessibilityLabel("Size")
                .accessibilityValue(sizeScale < 0.8 ? "Small" : sizeScale > 1.3 ? "Big" : "Normal")
            Image(systemName: isFish ? "fish.fill" : "leaf.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
            GlossyCircleButton(symbol: "plus", tint: Theme.sky, size: 46, label: "Bigger") {
                withAnimation(.spring(duration: 0.3)) { sizeScale = min(2, sizeScale + 0.25) }
            }
            // How it will be in the tank, in a word.
            Text(sizeWord)
                .font(Theme.font(18, .heavy))
                .foregroundStyle(.white)
                .frame(width: 92)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Capsule().fill(.black.opacity(0.12)))
    }

    private var nameRow: some View {
        HStack(spacing: 14) {
            if editingName {
                TextField("Name", text: $name)
                    .font(Theme.font(34, .heavy))
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .onSubmit { editingName = false }
                    .frame(width: 320, height: 64)
                    .background(Capsule().fill(.white))
                    .foregroundStyle(Theme.ink)
            } else {
                Text(name)
                    .font(Theme.font(44, .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: Color(hex: 0xC2410C).opacity(0.6), radius: 0, y: 3)
                    .contentTransition(.opacity)
            }
            GlossyCircleButton(symbol: editingName ? "checkmark" : "pencil", tint: Theme.sky, size: 48,
                               label: editingName ? "Done" : "Change the name") {
                editingName.toggle()
                nameFocused = editingName
                if !editingName, GameRules.cleanedName(name) == nil {
                    name = FishNames.random(avoiding: takenNames, pool: themeNames)
                }
            }
            // Right next to the pencil: roll for another name.
            GlossyCircleButton(symbol: "dice.fill", tint: Theme.sunshine, size: 48, label: "Another name") {
                withAnimation { name = FishNames.random(avoiding: takenNames, not: name, pool: themeNames) }
                editingName = false
                nameFocused = false
            }
        }
        .animation(.spring(duration: 0.3), value: editingName)
    }

    private var buttons: some View {
        HStack(spacing: 16) {
            GlossyCircleButton(symbol: "arrow.left.arrow.right", tint: Theme.violet, size: 56, caption: "Turn",
                               label: "Turn it round") {
                withAnimation(.spring(duration: 0.4)) {
                    creation.flip()
                    // The face turns round with the picture, so extra eyes
                    // (and where the child put them) are kept.
                    face.parts = face.parts.map { part in
                        var part = part
                        part.x = 1 - part.x
                        return part
                    }
                }
            }
            // Plants and decorations don't need eyes, a smile or a name.
            if isFish {
                // As many eyes as the child likes: each tap on Eyes adds one
                // more (drag it where it goes), − takes the newest one off.
                HStack(spacing: 6) {
                    GlossyCircleButton(symbol: "minus", tint: Theme.coral, size: 40, label: "One eye fewer") {
                        withAnimation(.spring(duration: 0.3)) { removeEye() }
                    }
                    .opacity(eyeCount == 0 ? 0.4 : 1)
                    .disabled(eyeCount == 0)
                    GlossyCircleButton(symbol: eyeCount == 0 ? "eye.slash" : "eyes", tint: Theme.coral, size: 56,
                                       caption: eyeCount > 1 ? "Eyes \(eyeCount)" : "Eyes",
                                       isSelected: eyeCount > 0, label: "One more eye") {
                        withAnimation(.spring(duration: 0.3)) { addEye() }
                    }
                    .disabled(eyeCount >= Self.maxEyes)
                }
                .guideTarget("madeEyes")
                GlossyCircleButton(symbol: mouthOn ? "mouth.fill" : "mouth", tint: Theme.hotPink, size: 56, caption: "Smile",
                                   isSelected: mouthOn, label: mouthOn ? "Take the smile off" : "Give it a smile") {
                    mouthOn.toggle()
                }
            }
            Spacer().frame(width: 12)
            GlossyPillButton(title: isFish ? "Let it swim!" : "Put it in my tank!",
                             symbol: isFish ? "fish.fill" : "sparkles", height: 72) {
                let cleaned = GameRules.cleanedName(name) ?? FishNames.random(avoiding: [])
                onDone(cleaned, chosenFace, row, sizeScale)
            }
            .guideTarget("madeGo")
        }
    }
}

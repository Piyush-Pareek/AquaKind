import AVFoundation
import Observation

/// "Bubbles!" → Bubbles swims to the glass. "Neela, spin!" → Neela comes and
/// spins. Listens for a few seconds after the child taps the mic, on this
/// iPad only, and matches what it hears against the fish's own names.
@Observable
final class FishVoice {
    enum State: Equatable {
        case idle
        case listening
        case heard(String)
        case failed(String)
    }

    private(set) var state: State = .idle
    /// What the child is saying, live.
    private(set) var transcript = ""
    /// Speaking didn't work: show buttons to call a fish by tapping instead.
    var offerButtons = false

    private var session: SpeechSession?
    private var timeout: Task<Void, Never>?
    private var fishes: [Fish] = []
    private var answered = false
    private var onCall: ((Fish.ID?, Trick?) -> Void)?
    /// The iPad's own speech failed once: the next try uses Apple's speech service.
    private var useServer = false
    private var retried = false

    /// Listens for up to 5 seconds. `onCall` runs when a fish's name is heard
    /// (nil = everyone: "Everyone, come!" or just "Jump!").
    func listen(for fishes: [Fish], onCall: @escaping (Fish.ID?, Trick?) -> Void) async {
        guard state != .listening else { return }
        self.fishes = fishes
        self.onCall = onCall
        retried = false
        await begin()
    }

    private func begin() async {
        answered = false
        transcript = ""
        offerButtons = false
        guard await NameListener.permissionsGranted() else {
            state = .failed("The mic is off. Ask a grown-up to turn it on in Settings. Or tap a fish's name:")
            offerButtons = true
            return
        }
        SoundPlayer.shared.pauseMusic()
        let hints = fishes.map(\.name) + Trick.allCases.map(\.rawValue)
        let session = SpeechSession(locale: Locale(identifier: "en-IN"), contextualStrings: hints, onDeviceOnly: !useServer)
        do {
            try session.start { [weak self] text, isFinal in
                Task { @MainActor in self?.receive(text, isFinal: isFinal) }
            }
        } catch {
            state = .failed("The mic isn't working right now. Tap a fish's name instead:")
            offerButtons = true
            SoundPlayer.shared.resume()
            return
        }
        self.session = session
        state = .listening
        // Long enough for a child to think of the name and say it.
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            self?.stop()
        }
    }

    func stop() {
        timeout?.cancel()
        timeout = nil
        let engineFailed = session?.engineFailed ?? false
        let silent = (session?.loudest ?? 1) < 0.002
        session?.stop()
        session = nil
        SoundPlayer.shared.resume()
        guard state == .listening else { return }
        if answered {
            state = .heard(transcript)
            return
        }
        // The iPad's own speech model isn't there (or failed): try once more
        // with Apple's speech service before giving up.
        if engineFailed && !retried && !useServer {
            retried = true
            useServer = true
            state = .idle
            Task { await begin() }
            return
        }
        // Say what actually went wrong, and offer buttons instead.
        if engineFailed {
            #if targetEnvironment(simulator)
            state = .failed("Talking to fish needs a real iPad (the Simulator can't understand speech). Tap a name:")
            #else
            state = .failed("I couldn't understand that. Try again, or tap a fish's name:")
            #endif
            offerButtons = true
        } else if silent {
            #if targetEnvironment(simulator)
            state = .failed("The Simulator can't hear your Mac's mic. Tap a fish's name:")
            #else
            state = .failed("The mic didn't hear anything. Speak a bit louder, or tap a name:")
            #endif
            offerButtons = true
        } else {
            state = .failed("I didn't hear a fish's name. Try again, or tap one:")
            offerButtons = true
        }
    }

    func reset() {
        stop()
        state = .idle
        offerButtons = false
    }

    private func receive(_ text: String?, isFinal: Bool) {
        guard state == .listening else { return }
        if let text { transcript = text }
        if !answered, let match = Self.match(transcript, fishes: fishes) {
            answered = true
            onCall?(match.0, match.1)
            // Give "…, roll!" a moment to arrive, then stop.
            if match.1 != nil || isFinal { stop() }
            return
        }
        if answered, let trick = Self.trick(in: transcript), let match = Self.match(transcript, fishes: fishes) {
            onCall?(match.0, trick)
            stop()
            return
        }
        // No name: "Jump!" (everyone jumps) or "Everyone, come here!".
        if !answered, Self.match(transcript, fishes: fishes) == nil {
            if let trick = Self.trick(in: transcript) {
                answered = true
                onCall?(nil, trick)
                stop()
                return
            }
            if Self.callsEveryone(transcript) {
                answered = true
                onCall?(nil, nil)
                stop()
                return
            }
        }
        if isFinal { stop() }
    }

    // MARK: Matching (kept simple and forgiving: kids' voices, Indian names)

    static func match(_ text: String, fishes: [Fish]) -> (Fish.ID, Trick?)? {
        let words = text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        guard !words.isEmpty else { return nil }
        // Single words, and pairs said as one ("Go lu" → "golu", "Bub bles").
        var heard = words
        for i in 0..<(words.count - 1) { heard.append(words[i] + words[i + 1]) }
        var best: (Fish.ID, Int)?
        for fish in fishes {
            let parts = fish.name.lowercased().split(separator: " ").map(String.init) + [fish.name.lowercased().replacingOccurrences(of: " ", with: "")]
            for word in heard {
                for part in parts where part.count >= 2 {
                    // Compare how they sound, not how they're spelt (Gollu, Goloo = Golu).
                    let a = sound(word), b = sound(part)
                    var d = min(distance(word, part), distance(a, b))
                    // "Bubblesy", "Golu-ji": the name at the start counts.
                    if a.hasPrefix(b) && b.count >= 3 { d = min(d, 1) }
                    let allowed = b.count >= 5 ? 2 : b.count >= 3 ? 1 : 0
                    if d <= allowed, d < (best?.1 ?? .max) { best = (fish.id, d) }
                }
            }
        }
        guard let best else { return nil }
        return (best.0, trick(in: text))
    }

    /// A rough "how it sounds" spelling: doubled letters once, oo→u, ee→i,
    /// ph→f, w→v, silent h after a consonant dropped.
    static func sound(_ word: String) -> String {
        var s = word.lowercased()
        for (a, b) in [("oo", "u"), ("ee", "i"), ("ph", "f"), ("w", "v"), ("ck", "k"), ("q", "k"),
                       ("bh", "b"), ("dh", "d"), ("th", "t"), ("kh", "k"), ("gh", "g"), ("y", "i"), ("z", "j")] {
            s = s.replacingOccurrences(of: a, with: b)
        }
        var out = ""
        for c in s where out.last != c { out.append(c) }
        return out
    }

    static func callsEveryone(_ text: String) -> Bool {
        let lower = text.lowercased()
        return ["everyone", "everybody", "all fish", "come here", "sab", "aao", "idhar"].contains { lower.contains($0) }
    }

    static func trick(in text: String) -> Trick? {
        let lower = text.lowercased()
        let words: [(String, Trick)] = [
            ("roll", .roll), ("spin", .spin), ("jump", .jump), ("flip", .flip), ("dance", .dance),
            ("ghoom", .spin), ("kood", .jump), ("naach", .dance),
        ]
        return words.first { lower.contains($0.0) }?.1
    }

    /// Letters to change to turn one word into another (Levenshtein).
    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var previous = row[0]
            row[0] = i
            for j in 1...b.count {
                let old = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, previous + (a[i - 1] == b[j - 1] ? 0 : 1))
                previous = old
            }
        }
        return row[b.count]
    }
}

/// Blow into the mic and bubbles come out. Measures how loud the mic is and
/// treats a steady loud "whoosh" as blowing.
@Observable
final class BubbleBlower {
    /// 0…1, how hard the child is blowing right now.
    private(set) var strength: Double = 0
    private(set) var isOn = false
    private(set) var failed: String?

    private var meter: MicMeter?
    private var timeout: Task<Void, Never>?
    private var silenceCheck: Task<Void, Never>?
    private var loudest: Float = -160

    /// Listens for `seconds` (the child can stop sooner).
    func start(seconds: Double = 12) async {
        guard !isOn else { return }
        failed = nil
        guard await AVAudioApplication.requestRecordPermission() else {
            failed = "The mic is off. Ask a grown-up to turn it on in Settings."
            return
        }
        SoundPlayer.shared.pauseMusic()
        let meter = MicMeter()
        do {
            try meter.start { [weak self] level in
                Task { @MainActor in self?.update(level) }
            }
        } catch {
            failed = "The mic isn't working right now."
            SoundPlayer.shared.resume()
            return
        }
        self.meter = meter
        isOn = true
        loudest = -160
        quiet = nil
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            self?.stop()
        }
        // A mic that sends total silence (the Simulator can't hear the Mac's mic).
        silenceCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard let self, self.isOn, self.loudest < -90 else { return }
            #if targetEnvironment(simulator)
            // So the bubbles can still be seen here: pretend puffs.
            self.failed = "The Simulator can't hear your Mac's mic, so here are pretend puffs. On an iPad, blow for real!"
            while self.isOn, !Task.isCancelled {
                self.strength = 0.7
                try? await Task.sleep(for: .seconds(0.9))
                self.strength = 0
                try? await Task.sleep(for: .seconds(0.7))
            }
            #else
            self.failed = "The mic isn't hearing anything. Blow right onto it!"
            #endif
        }
    }

    func stop() {
        timeout?.cancel()
        timeout = nil
        silenceCheck?.cancel()
        silenceCheck = nil
        meter?.stop()
        meter = nil
        isOn = false
        strength = 0
        SoundPlayer.shared.resume()
    }

    /// The room's own quiet level (it learns it while listening).
    private var quiet: Float?

    private func update(_ level: Float) {
        // Quiet room ≈ -50 dB, talking ≈ -30 dB, blowing close ≈ -15 dB, blowing
        // from an arm's length away ≈ -35 dB. Measure against the room itself,
        // so a gentle puff from further away still counts.
        loudest = max(loudest, level)
        let room = min(level, (quiet ?? level) + 0.04)   // drops to new lows, creeps up slowly
        quiet = room
        let s = Double(max(0, min(1, (level - room - 5) / 16)))
        strength = strength * 0.55 + s * 0.45
    }
}

/// The mic's loudness, measured off the main thread.
nonisolated final class MicMeter: @unchecked Sendable {
    private let engine = AVAudioEngine()

    struct Unavailable: Error {}

//    func start(onLevel: @escaping @Sendable (Float) -> Void) throws {
//        let audio = AVAudioSession.sharedInstance()
//        try audio.setCategory(.record, mode: .measurement)
//        try audio.setActive(true, options: .notifyOthersOnDeactivation)
//        let input = engine.inputNode
//        let format = input.outputFormat(forBus: 0)
//        guard format.sampleRate > 0 else { throw Unavailable() }
//        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
//            guard let data = buffer.floatChannelData?[0] else { return }
//            let n = Int(buffer.frameLength)
//            guard n > 0 else { return }
//            var sum: Float = 0
//            for i in 0..<n { sum += data[i] * data[i] }
//            let rms = (sum / Float(n)).squareRoot()
//            onLevel(20 * log10(max(rms, 0.000_01)))
//        }
//        engine.prepare()
//        try engine.start()
//    }
//
//    func stop() {
//        if engine.isRunning {
//            engine.stop()
//            engine.inputNode.removeTap(onBus: 0)
//        }
//        let audio = AVAudioSession.sharedInstance()
//        try? audio.setActive(false, options: .notifyOthersOnDeactivation)
//        try? audio.setCategory(.ambient)
//    }
    func start(onLevel: @escaping @Sendable (Float) -> Void) throws {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true, options: .notifyOthersOnDeactivation)
            
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { throw Unavailable() }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                guard let data = buffer.floatChannelData?[0] else { return }
                let n = Int(buffer.frameLength)
                guard n > 0 else { return }
                var sum: Float = 0
                for i in 0..<n { sum += data[i] * data[i] }
                let rms = (sum / Float(n)).squareRoot()
                onLevel(20 * log10(max(rms, 0.000_01)))
            }
            engine.prepare()
            try engine.start()
        }

        func stop() {
            if engine.isRunning {
                engine.stop()
                engine.inputNode.removeTap(onBus: 0)
            }
            let audio = AVAudioSession.sharedInstance()
            try? audio.setActive(false, options: .notifyOthersOnDeactivation)
            try? audio.setCategory(.ambient)
        }
}

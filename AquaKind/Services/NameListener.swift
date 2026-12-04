import AVFoundation
import Observation
import Speech

/// Listens for a few seconds while the child says a fish's name.
/// Uses on-device speech recognition when the iPad supports it.
/// Never blocks the game: if the mic is off or nothing is heard, the child
/// just types the name instead.
@Observable
final class NameListener {
    enum State: Equatable {
        case idle
        case listening
        case heard(String)
        case failed(String)
    }

    private(set) var state: State = .idle
    /// The best name heard so far, updated live while the child speaks.
    private(set) var partialName: String?

    private var session: SpeechSession?
    private var timeout: Task<Void, Never>?

    /// Indian English first, so names like "Motu" or "Chintu" come through.
    var locale = Locale(identifier: "en-IN")
    var listenSeconds: Double = 4

    func start() async {
        guard state != .listening else { return }
        partialName = nil
        guard await Self.permissionsGranted() else {
            state = .failed("The mic is off. You can type the name instead.")
            return
        }
        let session = SpeechSession(locale: locale)
        do {
            try session.start { [weak self] text, isFinal in
                Task { @MainActor in self?.receive(text, isFinal: isFinal) }
            }
        } catch {
            state = .failed("I couldn't hear you. You can type the name instead.")
            return
        }
        self.session = session
        state = .listening
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(self?.listenSeconds ?? 4))
            self?.stop()
        }
    }

    /// Stops listening and keeps whatever name was heard.
    func stop() {
        timeout?.cancel()
        timeout = nil
        session?.stop()
        session = nil
        guard state == .listening else { return }
        if let partialName {
            state = .heard(partialName)
        } else {
            state = .failed("I didn't catch that. Tap the mic and try again!")
        }
    }

    func reset() {
        stop()
        state = .idle
        partialName = nil
    }

    private func receive(_ text: String?, isFinal: Bool) {
        guard state == .listening else { return }
        if let text, let name = GameRules.nameFromSpeech(text) {
            partialName = name
        }
        if isFinal { stop() }
    }

    nonisolated static func permissionsGranted() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}

/// The audio + recognition plumbing. It runs off the main thread (audio
/// callbacks arrive on background queues), so it is kept out of the main actor.
nonisolated final class SpeechSession: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let request = SFSpeechAudioBufferRecognitionRequest()
    private let recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?

    struct Unavailable: Error {}

    /// - Parameter onDeviceOnly: keep speech on the iPad when it can. If the
    ///   iPad's own speech model isn't there, the caller retries with false.
    init(locale: Locale, contextualStrings: [String] = [], onDeviceOnly: Bool = true) {
        // Indian English if the iPad has it, else US English (names still work).
        let indian = SFSpeechRecognizer(locale: locale)
        recognizer = (indian?.isAvailable == true ? indian : nil)
            ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US")) ?? SFSpeechRecognizer()
        request.shouldReportPartialResults = true
        // Hints, so the fish's own names (Golu, Neela…) are heard right.
        request.contextualStrings = contextualStrings
        request.taskHint = .search
        // Speech stays on this iPad whenever it can understand it by itself
        // (children's privacy). Older iPads (and the Simulator) can't, so they
        // use Apple's speech service; AquaKind never records or keeps audio.
//        if recognizer?.supportsOnDeviceRecognition == true {
//            request.requiresOnDeviceRecognition = true
//        }
        // Speech stays on this iPad whenever it can understand it by itself
                // (children's privacy). Older iPads (and the Simulator) can't, so they
                // use Apple's speech service; AquaKind never records or keeps audio.
                if onDeviceOnly, recognizer?.supportsOnDeviceRecognition == true {
                    #if !targetEnvironment(simulator)
                    request.requiresOnDeviceRecognition = true
                    #endif
                }
        
    }

//    func start(onText: @escaping @Sendable (String?, Bool) -> Void) throws {
//        guard let recognizer, recognizer.isAvailable else { throw Unavailable() }
//
//        let audio = AVAudioSession.sharedInstance()
//        try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
//        try audio.setActive(true, options: .notifyOthersOnDeactivation)
//
//        let input = engine.inputNode
//        let format = input.outputFormat(forBus: 0)
//        guard format.sampleRate > 0 else { throw Unavailable() }
//        nonisolated(unsafe) let request = self.request
//        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
//            request.append(buffer)
//        }
//        engine.prepare()
//        try engine.start()
//
//        task = recognizer.recognitionTask(with: request) { result, error in
//            onText(result?.bestTranscription.formattedString, result?.isFinal ?? (error != nil))
//        }
//    }
//
//    func stop() {
//        if engine.isRunning {
//            engine.stop()
//            engine.inputNode.removeTap(onBus: 0)
//        }
//        request.endAudio()
//        task?.cancel()
//        task = nil
//        let audio = AVAudioSession.sharedInstance()
//        try? audio.setActive(false, options: .notifyOthersOnDeactivation)
//        try? audio.setCategory(.ambient)
//    }
    func start(onText: @escaping @Sendable (String?, Bool) -> Void) throws {
            guard let recognizer, recognizer.isAvailable else { throw Unavailable() }

            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audio.setActive(true, options: .notifyOthersOnDeactivation)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { throw Unavailable() }
            nonisolated(unsafe) let request = self.request
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                request.append(buffer)
                // How loud the mic is (to tell "nothing heard" from "mic is silent").
                if let data = buffer.floatChannelData?[0], buffer.frameLength > 0 {
                    var peak: Float = 0
                    for i in 0..<Int(buffer.frameLength) { peak = max(peak, abs(data[i])) }
                    self?.loudest = max(self?.loudest ?? 0, peak)
                }
            }
            engine.prepare()
            try engine.start()
            #if DEBUG
            print("AquaKind speech: listening with \(recognizer.locale.identifier), on-device: \(request.requiresOnDeviceRecognition)")
            #endif

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                if let error {
                    // The speech engine itself failed (it can't even start in the
                    // Simulator). Remember it, so the game can say so.
                    self?.engineFailed = true
                    #if DEBUG
                    print("AquaKind speech error: \(error)")
                    #endif
                }
                onText(result?.bestTranscription.formattedString, result?.isFinal ?? (error != nil))
            }
        }

        /// The speech engine reported an error (not just "nothing was said").
        private(set) var engineFailed = false

        /// The loudest sound so far (0 = total silence, 1 = very loud).
        private(set) var loudest: Float = 0

        func stop() {
            #if DEBUG
            print("AquaKind speech: stopped, loudest sound \(loudest)")
            #endif
            if engine.isRunning {
                engine.stop()
                engine.inputNode.removeTap(onBus: 0)
            }
            request.endAudio()
            task?.cancel()
            task = nil
            let audio = AVAudioSession.sharedInstance()
            try? audio.setActive(false, options: .notifyOthersOnDeactivation)
            try? audio.setCategory(.ambient)
        }
}

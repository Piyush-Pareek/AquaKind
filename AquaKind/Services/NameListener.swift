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

    private nonisolated static func permissionsGranted() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}

/// The audio + recognition plumbing. It runs off the main thread (audio
/// callbacks arrive on background queues), so it is kept out of the main actor.
private nonisolated final class SpeechSession: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let request = SFSpeechAudioBufferRecognitionRequest()
    private let recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?

    struct Unavailable: Error {}

    init(locale: Locale) {
        recognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer()
        request.shouldReportPartialResults = true
        request.taskHint = .search
        if recognizer?.supportsOnDeviceRecognition == true {
            request.requiresOnDeviceRecognition = true
        }
    }

    func start(onText: @escaping @Sendable (String?, Bool) -> Void) throws {
        guard let recognizer, recognizer.isAvailable else { throw Unavailable() }

        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audio.setActive(true, options: .notifyOthersOnDeactivation)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { throw Unavailable() }
        nonisolated(unsafe) let request = self.request
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        try engine.start()

        task = recognizer.recognitionTask(with: request) { result, error in
            onText(result?.bestTranscription.formattedString, result?.isFinal ?? (error != nil))
        }
    }

    func stop() {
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

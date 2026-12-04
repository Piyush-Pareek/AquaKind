import AVFoundation
import Foundation

/// One thing the guide says. `id` names the recording: put
/// `guide_<id>.m4a` (or `guide_<character>_<id>.m4a` for one guide only)
/// in the app and it's used instead of the built-in voice.
struct GuideLine: Equatable {
    let id: String
    let text: String
}

/// Plays the guide's lines, offline: a recording if there is one, else the
/// iPad's voice, or just a soft bubble sound (Dev panel → voice).
@MainActor
final class GuideVoice {
    static let shared = GuideVoice()

    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?

    /// Starts saying `line` and returns roughly how long it takes (seconds),
    /// so a scene can wait for it before moving on.
    @discardableResult
    func say(_ line: GuideLine, guide: GuideKind, mode: GuideVoiceMode) -> Double {
        stop()
        let words = Double(line.text.split(separator: " ").count)
        switch mode {
        case .bubbles:
            SoundPlayer.shared.play(.bubble, volume: 0.4)
            return 1.2 + words * 0.33
        case .recorded:
            if let url = recording(for: line, guide: guide),
               let audio = try? AVAudioPlayer(contentsOf: url) {
                player = audio
                audio.play()
                return audio.duration + 0.4
            }
            return speak(line.text, guide: guide, words: words)
        case .speech:
            return speak(line.text, guide: guide, words: words)
        }
    }

    /// True while the voice is actually playing (the guide's mouth follows this,
    /// so it never keeps talking after the voice has stopped).
    var isSpeaking: Bool { player?.isPlaying == true || synth.isSpeaking }

    func stop() {
        player?.stop()
        player = nil
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    }

    private func speak(_ text: String, guide: GuideKind, words: Double) -> Double {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-IN") ?? AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = 0.44
        utterance.pitchMultiplier = guide.pitch
        utterance.preUtteranceDelay = 0.1
        synth.speak(utterance)
        return 1.0 + words * 0.42
    }

    private func recording(for line: GuideLine, guide: GuideKind) -> URL? {
        for name in ["guide_\(guide.rawValue)_\(line.id)", "guide_\(line.id)"] {
            for ext in ["m4a", "mp3", "wav"] {
                if let url = Bundle.main.url(forResource: name, withExtension: ext) { return url }
            }
        }
        return nil
    }
}

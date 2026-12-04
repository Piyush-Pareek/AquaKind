import AVFoundation

/// The story's storm: steady rain and rolling thunder, made in code (no sound
/// files needed). Plays only while sounds are on.
@MainActor
final class StormSounds {
    static let shared = StormSounds()

    private let engine = AVAudioEngine()
    private let rainNode = AVAudioPlayerNode()
    private let thunderNode = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private lazy var rainBuffer = Self.makeRain(format: format)
    private lazy var thunderBuffer = Self.makeThunder(format: format)
    private var ready = false
    private(set) var raining = false

    private init() {}

    private func prepare() -> Bool {
        guard SoundPlayer.shared.soundsOn else { return false }
        if !ready {
            engine.attach(rainNode)
            engine.attach(thunderNode)
            engine.connect(rainNode, to: engine.mainMixerNode, format: format)
            engine.connect(thunderNode, to: engine.mainMixerNode, format: format)
            ready = true
        }
        if !engine.isRunning {
            do { try engine.start() } catch { return false }
        }
        return true
    }

    /// Rain, looping until `stop()`.
    func startRain(volume: Float = 0.5) {
        guard prepare() else { return }
        rainNode.volume = volume
        guard !raining, let buffer = rainBuffer else { return }
        rainNode.scheduleBuffer(buffer, at: nil, options: .loops)
        rainNode.play()
        raining = true
    }

    /// One clap of thunder (a crack, then a long low rumble).
    func thunder(volume: Float = 0.9) {
        guard prepare(), let buffer = thunderBuffer else { return }
        thunderNode.volume = volume
        thunderNode.scheduleBuffer(buffer, at: nil, options: .interrupts)
        thunderNode.play()
    }

    func stop() {
        rainNode.stop()
        thunderNode.stop()
        raining = false
        if engine.isRunning { engine.pause() }
    }

    // MARK: Making the sounds

    /// Rain: soft hiss (filtered noise) with lots of little drops on top.
    private static func makeRain(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let frames = AVAudioFrameCount(rate * 4)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var low: Float = 0
        var drop: Float = 0
        for i in 0..<Int(frames) {
            let white = Float.random(in: -1...1)
            low += 0.35 * (white - low)                 // soften the hiss
            if Float.random(in: 0...1) < 0.0009 { drop = Float.random(in: 0.3...0.7) }
            drop *= 0.985                               // each drop fades fast
            out[i] = 0.22 * low + drop * Float.random(in: -1...1) * 0.5
        }
        // Fade the ends into each other so the loop has no click.
        let fade = Int(rate * 0.05)
        for i in 0..<fade {
            let k = Float(i) / Float(fade)
            out[i] *= k
            out[Int(frames) - 1 - i] *= k
        }
        return buffer
    }

    /// Thunder: a sharp crack, then deep rumbling noise that rolls and fades.
    private static func makeThunder(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let seconds = 3.6
        let frames = AVAudioFrameCount(rate * seconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var brown: Float = 0
        var deep: Float = 0
        var peak: Float = 0.001
        for i in 0..<Int(frames) {
            let t = Float(i) / Float(rate)
            let white = Float.random(in: -1...1)
            brown = (brown + 0.02 * white) * 0.998      // rumbly noise
            deep += 0.06 * (brown - deep)               // even lower
            let crack = white * expf(-t * 18) * 0.9     // the first crack
            let roll = 1 + 0.45 * sinf(t * 7.5) * sinf(t * 2.1)   // it rolls
            let rumble = deep * 9 * roll * expf(-t * 1.1) * min(1, t * 12)
            let v = crack + rumble
            out[i] = v
            peak = max(peak, abs(v))
        }
        for i in 0..<Int(frames) { out[i] = out[i] / peak * 0.9 }
        return buffer
    }
}

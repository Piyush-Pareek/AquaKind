import AVFoundation
import Observation

/// Music and sound effects. The tracks are AquaKind's own (made by
/// `Tools/make_sounds.py`); swap any file for a GarageBand track with the
/// same name. Plays quietly alongside the iPad's other sounds and respects
/// the silent switch.
@Observable
final class SoundPlayer {
    static let shared = SoundPlayer()

    enum Track: String, CaseIterable, Identifiable {
        case morning = "music_morning"
        case play = "music_play"
        case night = "music_night"
        case coral = "music_coral"
        case sunny = "music_sunny"
        case ocean = "music_ocean"
        case treasure = "music_treasure"

        var id: String { rawValue }

        var title: String {
            switch self {
            case .morning: "Morning Reef"
            case .play: "Bubble Bounce"
            case .night: "Moonlight"
            case .coral: "Coral Dance"
            case .sunny: "Sunny Splash"
            case .ocean: "Ocean Lullaby"
            case .treasure: "Treasure March"
            }
        }

        var symbol: String {
            switch self {
            case .morning: "sunrise.fill"
            case .play: "circle.circle.fill"
            case .night: "moon.stars.fill"
            case .coral: "music.note"
            case .sunny: "sun.max.fill"
            case .ocean: "water.waves"
            case .treasure: "flag.fill"
            }
        }
    }

    /// The tune the child picked (nil: it changes with the time of day).
    var chosen: Track? {
        didSet {
            UserDefaults.standard.set(chosen?.rawValue, forKey: "musicChoice")
            if let chosen { play(chosen) } else { playMusic(bedtime: lastBedtime) }
        }
    }
    private var lastBedtime = GameRules.defaultBedtime

    enum Effect: String, CaseIterable {
        case glass = "sfx_glass"
        case bubble = "sfx_bubble"
        case shake = "sfx_shake"
        case chomp = "sfx_chomp"
        case sparkle = "sfx_sparkle"
        case whoosh = "sfx_whoosh"
        case grumpy = "sfx_grumpy"
        case yay = "sfx_yay"
        case camera = "sfx_camera"
    }

    var musicOn = true {
        didSet {
            UserDefaults.standard.set(musicOn, forKey: "musicOn")
            musicOn ? resume() : music?.pause()
        }
    }

    var soundsOn = true {
        didSet { UserDefaults.standard.set(soundsOn, forKey: "soundsOn") }
    }

    private var music: AVAudioPlayer?
    private var current: Track?
    private var effects: [Effect: [AVAudioPlayer]] = [:]

    private init() {
        let defaults = UserDefaults.standard
        musicOn = defaults.object(forKey: "musicOn") as? Bool ?? true
        soundsOn = defaults.object(forKey: "soundsOn") as? Bool ?? true
        chosen = defaults.string(forKey: "musicChoice").flatMap(Track.init(rawValue:))
    }

    /// Normal playback: mixes with other apps and obeys the silent switch.
//    func activate() {
//        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
//        try? AVAudioSession.sharedInstance().setActive(true)
//    }
    func activate() {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            try? AVAudioSession.sharedInstance().setActive(true)
        }
    /// The right music for the time of day: calm in the morning, playful in
    /// the afternoon, a lullaby near bedtime.
    func playMusic(for date: Date = .now, bedtime: Int = GameRules.defaultBedtime) {
        lastBedtime = bedtime
        if let chosen { play(chosen); return }
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minute = (c.hour ?? 12) * 60 + (c.minute ?? 0)
        let track: Track = minute >= bedtime - 60 || minute < 6 * 60 ? .night : minute < 12 * 60 ? .morning : .play
        play(track)
    }

    func play(_ track: Track) {
        guard track != current || music?.isPlaying != true else { return }
        current = track
        guard let url = Self.url(track.rawValue) else { return }
        let old = music
        old?.setVolume(0, fadeDuration: 1.2)
        Task {
            try? await Task.sleep(for: .seconds(1.3))
            old?.stop()
        }
        music = try? AVAudioPlayer(contentsOf: url)
        music?.numberOfLoops = -1
        music?.volume = 0
        guard musicOn else { return }
        activate()
        music?.play()
        music?.setVolume(0.45, fadeDuration: 1.5)
    }

    /// After the mic was used (calling fish, blowing bubbles).
    func resume() {
        guard musicOn, let music else { return }
        activate()
        if !music.isPlaying { music.play() }
        music.setVolume(0.45, fadeDuration: 0.8)
    }

    func pauseMusic() {
        music?.pause()
    }

    func play(_ effect: Effect, volume: Float = 0.8) {
        guard soundsOn else { return }
        // Reuse a player that's free, so quick taps can overlap.
        var pool = effects[effect] ?? []
        if let free = pool.first(where: { !$0.isPlaying }) {
            free.volume = volume
            free.currentTime = 0
            free.play()
            return
        }
        guard pool.count < 4, let url = Self.url(effect.rawValue),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = volume
        player.play()
        pool.append(player)
        effects[effect] = pool
    }

    private static func url(_ name: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "m4a")
            ?? Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Sounds")
    }
}

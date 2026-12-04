import Foundation

/// The friendly sea guide who tells the story and shows the child around.
/// Which one is used is picked in the Dev panel (team testing).
enum GuideKind: String, CaseIterable, Identifiable {
    case turtle, seahorse, octopus, jellyfish

    var id: String { rawValue }

    /// The name the child hears.
    var name: String {
        switch self {
        case .turtle: "Grandma Turtle"
        case .seahorse: "Lehar"
        case .octopus: "Inku"
        case .jellyfish: "Jugnu"
        }
    }

    /// How they introduce themselves.
    var hello: String {
        switch self {
        case .turtle: "I'm Grandma Turtle. I've lived in the river for a hundred years!"
        case .seahorse: "I'm Lehar, the little seahorse. Lehar means wave!"
        case .octopus: "I'm Inku the octopus. I have eight arms for eight big hugs!"
        case .jellyfish: "I'm Jugnu the jellyfish. I glow like a firefly!"
        }
    }

    var devTitle: String {
        switch self {
        case .turtle: "🐢 Grandma Turtle"
        case .seahorse: "🦄 Lehar (seahorse)"
        case .octopus: "🐙 Inku (octopus)"
        case .jellyfish: "🪼 Jugnu (jellyfish)"
        }
    }

    /// Built-in voice pitch, so each guide sounds a little different.
    var pitch: Float {
        switch self {
        case .turtle: 0.92
        case .seahorse: 1.3
        case .octopus: 1.15
        case .jellyfish: 1.22
        }
    }
}

/// How the guide's lines are heard.
enum GuideVoiceMode: String, CaseIterable, Identifiable {
    /// Our own recorded audio (guide_<line>.m4a in the app). Lines without a
    /// recording yet fall back to the built-in voice, so nothing is silent.
    case recorded
    /// Speech bubbles with a soft bubble sound, no voice.
    case bubbles
    /// The iPad's built-in voice (offline).
    case speech

    var id: String { rawValue }

    var devTitle: String {
        switch self {
        case .recorded: "Recorded voice"
        case .bubbles: "Text bubbles only"
        case .speech: "iPad voice"
        }
    }
}

/// How the opening story is shown.
enum IntroStoryMode: String, CaseIterable, Identifiable {
    /// Scenes animated in the app, in the logo's cartoon style.
    case animated
    /// A video the team made (IntroStory.mp4 in the app). Falls back to the
    /// animated story if the file isn't there.
    case video

    var id: String { rawValue }

    var devTitle: String {
        switch self {
        case .animated: "Animated in the app"
        case .video: "Our video (IntroStory.mp4)"
        }
    }
}

/// UserDefaults keys for the Dev panel switches (use with @AppStorage).
enum GuideSettings {
    static let character = "guide.character"
    static let voice = "guide.voice"
    static let story = "guide.storyMode"
    static let splash = "guide.showSplash"
}

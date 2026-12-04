import AVFoundation
import UserNotifications

/// The fish says a few words out loud (a high, friendly voice), as long as
/// sounds are on.
@MainActor
final class FishSpeaker {
    private let synth = AVSpeechSynthesizer()

    func say(_ text: String, pitch: Float = 1.55) {
        guard SoundPlayer.shared.soundsOn else { return }
        let u = AVSpeechUtterance(string: text)
        u.pitchMultiplier = pitch
        u.rate = 0.48
        u.voice = AVSpeechSynthesisVoice(language: "en-IN") ?? AVSpeechSynthesisVoice(language: "en-GB")
        synth.stopSpeaking(at: .word)
        synth.speak(u)
    }

    func stop() { synth.stopSpeaking(at: .immediate) }
}

/// Gentle reminders from the fish: breakfast, dinner and bedtime. They can
/// be switched off in Profile.
enum FishReminders {
    private static let ids = ["aq.breakfast", "aq.dinner", "aq.bedtime"]

    static func refresh(_ game: GameState) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard game.data.fishReminders, game.data.onboarding == .done else { return }
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        } else if settings.authorizationStatus == .denied {
            return
        }
        let fish = game.bubbles?.name ?? "Bubbles"
        let name = game.childName
        let bedtime = game.data.bedtime
        let list: [(String, Int, String)] = [
            (ids[0], 7 * 60 + 30, "Good morning, \(name)! My tummy is rumbling… breakfast? 🍽️"),
            (ids[1], max(17 * 60, bedtime - 120), "\(name), it's nearly dinner time in my tank! 🐟"),
            (ids[2], bedtime - 10, "Time to sleep soon. Goodnight, \(name)! 🌙"),
        ]
        for (id, minute, text) in list {
            let content = UNMutableNotificationContent()
            content.title = fish
            content.body = text
            content.sound = .default
            var when = DateComponents()
            when.hour = minute / 60
            when.minute = minute % 60
            let request = UNNotificationRequest(identifier: id, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true))
            try? await center.add(request)
        }
    }
}

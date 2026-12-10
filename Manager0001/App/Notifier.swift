import Foundation
import UserNotifications

/// Local notifications the refresh pipeline can raise. Mocked in tests.
protocol Notifying {
    func editionReady(label: String, newStories: Int)
    func resultIn(_ text: String)
    func bigRumour(club: String, headline: String)
    func scheduleMatchday(_ fixtures: [(id: String, title: String, kickOff: Date)])
}

struct SilentNotifier: Notifying {
    func editionReady(label: String, newStories: Int) {}
    func resultIn(_ text: String) {}
    func bigRumour(club: String, headline: String) {}
    func scheduleMatchday(_ fixtures: [(id: String, title: String, kickOff: Date)]) {}
}

/// Local notifications through UNUserNotificationCenter. Each kind has its own Settings toggle.
struct LocalNotifier: Notifying {
    var settings: AppSettings

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    private func post(id: String, title: String, body: String, at date: Date? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        var trigger: UNNotificationTrigger?
        if let date, date > Date() {
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func editionReady(label: String, newStories: Int) {
        guard settings.notifyEdition, newStories > 0 else { return }
        let body = newStories == 1 ? L("\(label): 1 new story for your clubs") : L("\(label): \(newStories) new stories for your clubs")
        post(id: "edition", title: L("Edition ready"), body: body)
    }

    func resultIn(_ text: String) {
        guard settings.notifyResult else { return }
        post(id: "result-\(text)", title: L("Result in"), body: text)
    }

    func bigRumour(club: String, headline: String) {
        guard settings.notifyBigRumour else { return }
        post(id: "rumour-\(headline)", title: L("Big rumour: \(club)"), body: headline)
    }

    /// Three hours before each followed club's kick-off. Old matchday reminders are cleared first.
    func scheduleMatchday(_ fixtures: [(id: String, title: String, kickOff: Date)]) {
        let centre = UNUserNotificationCenter.current()
        centre.getPendingNotificationRequests { pending in
            let old = pending.map { $0.identifier }.filter { $0.hasPrefix("matchday-") }
            centre.removePendingNotificationRequests(withIdentifiers: old)
            guard settings.notifyMatchday else { return }
            for fixture in fixtures.prefix(20) {
                let when = fixture.kickOff.addingTimeInterval(-3 * 3600)
                guard when > Date() else { continue }
                let title = fixture.title
                let time = Wording.time(fixture.kickOff)
                post(id: "matchday-\(fixture.id)", title: L("Matchday"), body: L("\(title), kick-off \(time)"), at: when)
            }
        }
    }
}

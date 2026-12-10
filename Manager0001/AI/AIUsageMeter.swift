import Foundation

/// Counts cloud AI calls: requests and approximate tokens this month, and calls today against
/// the daily cap. On-device runs are free and are never counted.
final class AIUsageMeter {
    static let defaultDailyCap = 60

    private let defaults: UserDefaults
    private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
    }

    private func stamp(_ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter.string(from: now())
    }

    private var monthKey: String { stamp("yyyy-MM") }
    private var dayKey: String { stamp("yyyy-MM-dd") }

    var requestsThisMonth: Int { defaults.integer(forKey: "ai.usage.requests.\(monthKey)") }
    var tokensThisMonth: Int { defaults.integer(forKey: "ai.usage.tokens.\(monthKey)") }
    var callsToday: Int { defaults.integer(forKey: "ai.usage.day.\(dayKey)") }

    func canCall(cap: Int) -> Bool { callsToday < max(cap, 0) }

    /// Tokens are estimated at four characters each, which is close enough for a running total.
    func record(promptCharacters: Int, responseCharacters: Int) {
        let tokens = (promptCharacters + responseCharacters) / 4
        defaults.set(requestsThisMonth + 1, forKey: "ai.usage.requests.\(monthKey)")
        defaults.set(tokensThisMonth + tokens, forKey: "ai.usage.tokens.\(monthKey)")
        defaults.set(callsToday + 1, forKey: "ai.usage.day.\(dayKey)")
    }

    func reset() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("ai.usage.") {
            defaults.removeObject(forKey: key)
        }
    }
}

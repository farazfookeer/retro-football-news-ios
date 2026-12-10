import Foundation
import Observation

/// User preferences and small pieces of app state, kept in UserDefaults.
/// Secrets never go here: AI keys live in the Keychain only.
@Observable
final class AppSettings {
    @ObservationIgnored let defaults: UserDefaults

    var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }
    var sampleMode: Bool { didSet { defaults.set(sampleMode, forKey: "sampleMode") } }
    var managerName: String { didSet { defaults.set(managerName, forKey: "managerName") } }
    var classicNames: Bool { didSet { defaults.set(classicNames, forKey: "classicNames") } }
    var scanlines: Bool { didSet { defaults.set(scanlines, forKey: "scanlines") } }
    var clickSound: Bool { didSet { defaults.set(clickSound, forKey: ClickSound.settingKey) } }
    /// Refresh times as minutes after midnight, local time. Defaults 06:45 and 18:45.
    var morningMinutes: Int { didSet { defaults.set(morningMinutes, forKey: "morningMinutes") } }
    var eveningMinutes: Int { didSet { defaults.set(eveningMinutes, forKey: "eveningMinutes") } }
    var notifyEdition: Bool { didSet { defaults.set(notifyEdition, forKey: "notifyEdition") } }
    var notifyMatchday: Bool { didSet { defaults.set(notifyMatchday, forKey: "notifyMatchday") } }
    var notifyResult: Bool { didSet { defaults.set(notifyResult, forKey: "notifyResult") } }
    var notifyBigRumour: Bool { didSet { defaults.set(notifyBigRumour, forKey: "notifyBigRumour") } }
    var briefingEnabled: Bool { didSet { defaults.set(briefingEnabled, forKey: "briefingEnabled") } }
    /// Followed clubs in the user's order. The first is the primary club. At most five.
    var favourites: [String] { didSet { defaults.set(favourites, forKey: "favourites") } }
    /// The club chosen in the switcher, or nil for "All favourites".
    var activeClub: String? { didSet { defaults.set(activeClub, forKey: "activeClub") } }

    var aiModeStorage: String { didSet { defaults.set(aiModeStorage, forKey: "aiMode") } }
    var aiModels: [String: String] { didSet { defaults.set(aiModels, forKey: "aiModels") } }
    var compatibleBaseURL: String { didSet { defaults.set(compatibleBaseURL, forKey: "compatibleBaseURL") } }
    var dailyCap: Int { didSet { defaults.set(dailyCap, forKey: "dailyCap") } }
    var preferredCloudStorage: String { didSet { defaults.set(preferredCloudStorage, forKey: "preferredCloud") } }

    var lastEditionDate: Date? { didSet { defaults.set(lastEditionDate, forKey: "lastEditionDate") } }
    var lastEditionLabel: String { didSet { defaults.set(lastEditionLabel, forKey: "lastEditionLabel") } }
    var matchDataAsOf: Date? { didSet { defaults.set(matchDataAsOf, forKey: "matchDataAsOf") } }
    var unmatchedNames: [String] { didSet { defaults.set(unmatchedNames, forKey: "unmatchedNames") } }
    /// Competitions (raw values) that had no open data file at the last refresh.
    var missingCompetitions: [String] { didSet { defaults.set(missingCompetitions, forKey: "missingCompetitions") } }
    var matchFileETags: [String: String] { didSet { defaults.set(matchFileETags, forKey: "matchFileETags") } }
    /// Status line per match file, shown on the Sources screen.
    var matchFileStatus: [String: String] { didSet { defaults.set(matchFileStatus, forKey: "matchFileStatus") } }
    var calendarStatus: [String: String] { didSet { defaults.set(calendarStatus, forKey: "calendarStatus") } }
    var adjustmentsJSON: String { didSet { defaults.set(adjustmentsJSON, forKey: "adjustmentsJSON") } }

    var isOffline = false
    /// Why the last Scout Report could not be written, in plain words. Not persisted.
    var lastAIError: String?

    static let maxFavourites = 5

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        onboarded = defaults.bool(forKey: "onboarded")
        sampleMode = defaults.bool(forKey: "sampleMode")
        managerName = defaults.string(forKey: "managerName") ?? ""
        classicNames = defaults.object(forKey: "classicNames") as? Bool ?? true
        scanlines = defaults.bool(forKey: "scanlines")
        clickSound = defaults.bool(forKey: ClickSound.settingKey)
        morningMinutes = defaults.object(forKey: "morningMinutes") as? Int ?? (6 * 60 + 45)
        eveningMinutes = defaults.object(forKey: "eveningMinutes") as? Int ?? (18 * 60 + 45)
        notifyEdition = defaults.bool(forKey: "notifyEdition")
        notifyMatchday = defaults.bool(forKey: "notifyMatchday")
        notifyResult = defaults.bool(forKey: "notifyResult")
        notifyBigRumour = defaults.bool(forKey: "notifyBigRumour")
        briefingEnabled = defaults.bool(forKey: "briefingEnabled")
        favourites = defaults.stringArray(forKey: "favourites") ?? []
        activeClub = defaults.string(forKey: "activeClub")
        aiModeStorage = defaults.string(forKey: "aiMode") ?? "auto"
        aiModels = defaults.dictionary(forKey: "aiModels") as? [String: String] ?? [:]
        compatibleBaseURL = defaults.string(forKey: "compatibleBaseURL") ?? ""
        dailyCap = defaults.object(forKey: "dailyCap") as? Int ?? AIUsageMeter.defaultDailyCap
        preferredCloudStorage = defaults.string(forKey: "preferredCloud") ?? AIProviderKind.anthropic.rawValue
        lastEditionDate = defaults.object(forKey: "lastEditionDate") as? Date
        lastEditionLabel = defaults.string(forKey: "lastEditionLabel") ?? ""
        matchDataAsOf = defaults.object(forKey: "matchDataAsOf") as? Date
        unmatchedNames = defaults.stringArray(forKey: "unmatchedNames") ?? []
        missingCompetitions = defaults.stringArray(forKey: "missingCompetitions") ?? []
        matchFileETags = defaults.dictionary(forKey: "matchFileETags") as? [String: String] ?? [:]
        matchFileStatus = defaults.dictionary(forKey: "matchFileStatus") as? [String: String] ?? [:]
        calendarStatus = defaults.dictionary(forKey: "calendarStatus") as? [String: String] ?? [:]
        adjustmentsJSON = defaults.string(forKey: "adjustmentsJSON") ?? ""
    }

    var aiMode: AIMode {
        get { AIMode(storageValue: aiModeStorage) }
        set { aiModeStorage = newValue.storageValue }
    }

    var aiSettings: AISettings {
        var models: [AIProviderKind: String] = [:]
        for (key, value) in aiModels {
            if let kind = AIProviderKind(rawValue: key) { models[kind] = value }
        }
        return AISettings(
            mode: aiMode,
            models: models,
            compatibleBaseURL: compatibleBaseURL,
            dailyCap: dailyCap,
            preferredCloud: AIProviderKind(rawValue: preferredCloudStorage) ?? .anthropic
        )
    }

    /// Official points adjustments: the bundled list until the user edits it in Settings.
    var adjustments: [PointsAdjustment] {
        get {
            if !adjustmentsJSON.isEmpty, let data = adjustmentsJSON.data(using: .utf8),
               let list = try? JSONDecoder().decode([PointsAdjustment].self, from: data) {
                return list
            }
            guard let url = Bundle.main.url(forResource: "PointsAdjustments", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let list = try? JSONDecoder().decode([PointsAdjustment].self, from: data)
            else { return [] }
            return list
        }
        set {
            let data = (try? JSONEncoder().encode(newValue)) ?? Data("[]".utf8)
            adjustmentsJSON = String(data: data, encoding: .utf8) ?? "[]"
        }
    }

    /// Clears every stored preference (used by "Reset app data").
    func resetAll() {
        if defaults === UserDefaults.standard, let id = Bundle.main.bundleIdentifier {
            defaults.removePersistentDomain(forName: id)
        }
    }

    static func timeText(minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }
}

/// Date and number wording used across the app.
enum Wording {
    /// "3rd" in English, and the local form in other languages ("3.º", "3º", "3.", "3e").
    static func ordinal(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = AppLanguage.locale
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    private static func formatter(_ format: String, zone: TimeZone = .current) -> DateFormatter {
        let f = DateFormatter()
        f.locale = AppLanguage.locale
        f.timeZone = zone
        f.dateFormat = format
        return f
    }

    /// "Thu 10 Dec 2026", the in-game date.
    static func gameDate(_ date: Date) -> String { formatter("EEE d MMM yyyy").string(from: date) }
    static func shortDay(_ date: Date) -> String { formatter("d MMM").string(from: date) }
    static func weekdayDay(_ date: Date) -> String { formatter("EEE d MMM").string(from: date) }
    static func time(_ date: Date) -> String { formatter("HH:mm").string(from: date) }
    static func dayMonthYear(_ date: Date) -> String { formatter("d MMM yyyy").string(from: date) }
    /// For dates stored at noon UTC because no kick-off time is published.
    static func weekdayDayUTC(_ date: Date) -> String {
        formatter("EEE d MMM", zone: TimeZone(identifier: "UTC") ?? .gmt).string(from: date)
    }

    static func ago(_ date: Date, now: Date = Date()) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        if seconds < 3600 {
            let minutes = max(1, Int(seconds / 60))
            return minutes == 1 ? L("1 minute ago") : L("\(minutes) minutes ago")
        }
        if seconds < 86_400 {
            let hours = Int(seconds / 3600)
            return hours == 1 ? L("1 hour ago") : L("\(hours) hours ago")
        }
        let days = Int(seconds / 86_400)
        return days == 1 ? L("1 day ago") : L("\(days) days ago")
    }

    static func editionLabel(for date: Date) -> String {
        Calendar.current.component(.hour, from: date) < 12 ? L("Morning edition") : L("Evening edition")
    }
}

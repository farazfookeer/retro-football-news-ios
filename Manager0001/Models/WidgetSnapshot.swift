import Foundation

/// The small bundle of display-ready data the app writes for its widgets after every refresh.
/// The widget extension never opens the database: it only reads this file from the shared app group.
struct WidgetSnapshot: Codable, Equatable {
    struct NextMatch: Codable, Equatable {
        var opponent: String
        var isHome: Bool
        var kickOff: Date
        var hasTime: Bool
        var competition: String
    }

    struct Headline: Codable, Equatable {
        var title: String
        var source: String
        var published: Date
        var isGossip: Bool
    }

    struct ScoutLine: Codable, Equatable {
        var headline: String
        var confidence: String? // nil when the line is a plain gossip headline, not AI-written
    }

    var updated: Date
    var clubName: String
    var clubCode: String
    var founded: Int?
    var primaryHex: String
    var secondaryHex: String
    var positionText: String // "3rd in Premier League"
    var nextMatch: NextMatch?
    var headline: Headline?
    var scoutLines: [ScoutLine]
    var scoutIsAI: Bool
    var aiProviderLabel: String?

    static let fileName = "widget-snapshot.json"

    static var placeholder: WidgetSnapshot {
        WidgetSnapshot(
            updated: Date(),
            clubName: "Liverpool",
            clubCode: "LIV",
            founded: 1892,
            primaryHex: "C8102E",
            secondaryHex: "F6EB61",
            positionText: "3rd in Premier League",
            nextMatch: NextMatch(opponent: "Leeds", isHome: true, kickOff: Date().addingTimeInterval(86_400 * 2), hasTime: true, competition: "LGE"),
            headline: Headline(title: L("Open the app to load the latest edition."), source: AppName.title(), published: Date(), isGossip: false),
            scoutLines: [
                ScoutLine(headline: L("Open the app to load the scout report."), confidence: nil)
            ],
            scoutIsAI: false,
            aiProviderLabel: nil
        )
    }

    private static var appGroupID: String? {
        Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String
    }

    static var fileURL: URL? {
        guard let group = appGroupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { return nil }
        return container.appendingPathComponent(fileName)
    }

    static func load() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    @discardableResult
    func save() -> Bool {
        guard let url = WidgetSnapshot.fileURL else { return false }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(self) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }
}

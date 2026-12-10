import Foundation
import SwiftData

@Model
final class League {
    @Attribute(.unique) var code: String // "ENG", "ESP", "ITA", "GER", "FRA"
    var name: String // "Premier League"
    var isFollowed: Bool

    init(code: String, name: String, isFollowed: Bool = false) {
        self.code = code
        self.name = name
        self.isFollowed = isFollowed
    }
}

/// Static facts about the five leagues the app covers. Membership always follows today's season.
struct LeagueInfo: Identifiable, Hashable {
    var code: String
    var name: String
    var country: String
    var language: String
    var googleRegion: String
    var fileCode: String
    var timeZoneID: String
    var cupCompetitions: [Competition]
    var id: String { code }

    static let all: [LeagueInfo] = [
        LeagueInfo(code: "ENG", name: "Premier League", country: "England", language: "en", googleRegion: "GB", fileCode: "en.1", timeZoneID: "Europe/London", cupCompetitions: [.faCup, .eflCup]),
        LeagueInfo(code: "ESP", name: "La Liga", country: "Spain", language: "es", googleRegion: "ES", fileCode: "es.1", timeZoneID: "Europe/Madrid", cupCompetitions: [.copaDelRey]),
        LeagueInfo(code: "ITA", name: "Serie A", country: "Italy", language: "it", googleRegion: "IT", fileCode: "it.1", timeZoneID: "Europe/Rome", cupCompetitions: [.coppaItalia]),
        LeagueInfo(code: "GER", name: "Bundesliga", country: "Germany", language: "de", googleRegion: "DE", fileCode: "de.1", timeZoneID: "Europe/Berlin", cupCompetitions: [.dfbPokal]),
        LeagueInfo(code: "FRA", name: "Ligue 1", country: "France", language: "fr", googleRegion: "FR", fileCode: "fr.1", timeZoneID: "Europe/Paris", cupCompetitions: [.coupeDeFrance])
    ]

    static func find(_ code: String?) -> LeagueInfo? {
        guard let code else { return nil }
        return all.first { $0.code == code }
    }

    static func name(for code: String?) -> String {
        find(code)?.name ?? (code ?? "")
    }
}

/// Every competition the app can show.
enum Competition: String, CaseIterable, Codable {
    case league = "LEAGUE"
    case championsLeague = "UCL"
    case faCup = "FA_CUP"
    case eflCup = "EFL_CUP"
    case copaDelRey = "COPA_DEL_REY"
    case coppaItalia = "COPPA_ITALIA"
    case dfbPokal = "DFB_POKAL"
    case coupeDeFrance = "COUPE_DE_FRANCE"
    case other = "OTHER"

    var displayName: String {
        switch self {
        case .league: return "League"
        case .championsLeague: return "Champions League"
        case .faCup: return "FA Cup"
        case .eflCup: return "EFL Cup"
        case .copaDelRey: return "Copa del Rey"
        case .coppaItalia: return "Coppa Italia"
        case .dfbPokal: return "DFB-Pokal"
        case .coupeDeFrance: return "Coupe de France"
        case .other: return "Other"
        }
    }

    /// Short tag shown on fixture and result rows.
    var tag: String {
        switch self {
        case .league: return "LGE"
        case .championsLeague: return "UCL"
        case .faCup: return "FAC"
        case .eflCup: return "EFL"
        case .copaDelRey: return "CDR"
        case .coppaItalia: return "COP"
        case .dfbPokal: return "DFB"
        case .coupeDeFrance: return "CDF"
        case .other: return "OTH"
        }
    }

    /// Time zone that published kick-off times are written in.
    var timeZoneID: String {
        switch self {
        case .faCup, .eflCup: return "Europe/London"
        case .copaDelRey: return "Europe/Madrid"
        case .coppaItalia: return "Europe/Rome"
        case .dfbPokal: return "Europe/Berlin"
        case .coupeDeFrance, .championsLeague, .league, .other: return "Europe/Paris"
        }
    }
}

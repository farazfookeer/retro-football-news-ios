import Foundation
import SwiftData

@Model
final class Match {
    @Attribute(.unique) var key: String // "<leagueCode or competition>|<season>|<date>|<home>|<away>"
    var competition: String // "LEAGUE", "UCL", "FA_CUP", "EFL_CUP", "COPA_DEL_REY", "COPPA_ITALIA", "DFB_POKAL", "COUPE_DE_FRANCE"
    var leagueCode: String? // set for league matches
    var season: String // "2026-27"; only the current season is stored
    var round: String // "Matchday 15", "League phase MD6", "Quarter-final"
    var stage: String // "league", "leaguePhase" or "knockout"
    var date: Date // kick-off, stored UTC; noon UTC on the day if no time is published
    var hasTime: Bool
    var homeSlug: String // non-followed or non-top-five clubs (e.g. Porto) get a slug from their name
    var awaySlug: String
    var homeName: String // display fallback for clubs not in Teams.json
    var awayName: String
    var homeGoals: Int? // nil until played
    var awayGoals: Int?
    var halfTime: String? // "1-0"
    var extraTime: String? // "1-1 aet"
    var penalties: String? // "6-5"
    var leg: Int // 0 = single match, 1 or 2 = leg of a two-legged tie
    var aggregate: String? // "3-2 on aggregate", set on the second leg, home side first
    var source: String // "fixturedownload", "openfootball" or "club calendar"

    init(record: MatchRecord) {
        key = record.key
        competition = record.competition
        leagueCode = record.leagueCode
        season = record.season
        round = record.round
        stage = record.stage
        date = record.date
        hasTime = record.hasTime
        homeSlug = record.homeSlug
        awaySlug = record.awaySlug
        homeName = record.homeName
        awayName = record.awayName
        homeGoals = record.homeGoals
        awayGoals = record.awayGoals
        halfTime = record.halfTime
        extraTime = record.extraTime
        penalties = record.penalties
        leg = record.leg
        aggregate = record.aggregate
        source = record.source
    }

    func apply(_ record: MatchRecord) {
        competition = record.competition
        leagueCode = record.leagueCode
        season = record.season
        round = record.round
        stage = record.stage
        date = record.date
        hasTime = record.hasTime
        homeSlug = record.homeSlug
        awaySlug = record.awaySlug
        homeName = record.homeName
        awayName = record.awayName
        homeGoals = record.homeGoals
        awayGoals = record.awayGoals
        halfTime = record.halfTime
        extraTime = record.extraTime
        penalties = record.penalties
        leg = record.leg
        aggregate = record.aggregate
        source = record.source
    }

    var record: MatchRecord {
        MatchRecord(
            competition: competition, leagueCode: leagueCode, season: season, round: round, stage: stage, date: date,
            hasTime: hasTime, homeSlug: homeSlug, awaySlug: awaySlug, homeName: homeName, awayName: awayName,
            homeGoals: homeGoals, awayGoals: awayGoals, halfTime: halfTime, extraTime: extraTime,
            penalties: penalties, leg: leg, aggregate: aggregate, source: source
        )
    }
}

/// Plain value form of a match. Parsers, the merger and the table calculator all work on this.
struct MatchRecord: Hashable, Codable {
    var competition: String
    var leagueCode: String?
    var season: String
    var round: String
    var stage: String = MatchStage.league
    var date: Date
    var hasTime: Bool
    var homeSlug: String
    var awaySlug: String
    var homeName: String
    var awayName: String
    var homeGoals: Int?
    var awayGoals: Int?
    var halfTime: String?
    var extraTime: String?
    var penalties: String?
    var leg: Int = 0
    var aggregate: String?
    var source: String = MatchSource.openFootball

    var isPlayed: Bool { homeGoals != nil && awayGoals != nil }

    var key: String {
        let prefix = leagueCode ?? competition
        return "\(prefix)|\(season)|\(MatchRecord.dayFormatter.string(from: date))|\(homeSlug)|\(awaySlug)"
    }

    func involves(_ slug: String) -> Bool { homeSlug == slug || awaySlug == slug }

    /// "W", "D" or "L" from the given club's point of view, counting only the 90 or 120 minutes.
    /// A shoot-out win counts as a win for chips and form strips.
    func outcome(for slug: String) -> String? {
        guard let h = homeGoals, let a = awayGoals, involves(slug) else { return nil }
        var home = h
        var away = a
        if let extra = extraTime, let parsed = MatchRecord.parseScore(extra) {
            home = parsed.0
            away = parsed.1
        }
        if home == away, let pens = penalties, let parsed = MatchRecord.parseScore(pens) {
            home = parsed.0
            away = parsed.1
        }
        let mine = homeSlug == slug ? home : away
        let theirs = homeSlug == slug ? away : home
        if mine > theirs { return "W" }
        if mine < theirs { return "L" }
        return "D"
    }

    static func parseScore(_ text: String) -> (Int, Int)? {
        let digits = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard digits.count >= 2 else { return nil }
        return (digits[0], digits[1])
    }

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}

enum MatchStage {
    static let league = "league"
    static let leaguePhase = "leaguePhase"
    static let knockout = "knockout"
}

enum MatchSource {
    static let fixtureFeed = "fixturedownload"
    static let openFootball = "openfootball"
    /// Sources that publish whole competitions, as opposed to one club's calendar.
    static let wholeCompetition: Set<String> = [fixtureFeed, openFootball]
    static let clubCalendar = "club calendar"
    static let sample = "sample"
}

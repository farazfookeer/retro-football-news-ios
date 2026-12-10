import Foundation

/// Builds every table the app shows from the stored matches.
enum LeagueTables {
    static let championsLeagueKey = "UCL"

    /// League tables keyed by league code, plus the Champions League league-phase table under "UCL".
    static func compute(matches: [MatchRecord], adjustments: [PointsAdjustment], season: String) -> [String: [TableRow]] {
        var tables: [String: [TableRow]] = [:]
        for league in LeagueInfo.all {
            let leagueMatches = matches.filter { $0.competition == Competition.league.rawValue && $0.leagueCode == league.code }
            guard !leagueMatches.isEmpty else { continue }
            let relevant = adjustments.filter { $0.league == league.code && $0.season == season }
            tables[league.code] = TableCalculator.table(matches: leagueMatches, rules: TableRules.order(for: league.code), adjustments: relevant)
        }
        let leaguePhase = matches.filter {
            $0.competition == Competition.championsLeague.rawValue && $0.stage == MatchStage.leaguePhase && $0.source != MatchSource.clubCalendar
        }
        if !leaguePhase.isEmpty {
            tables[championsLeagueKey] = TableCalculator.table(matches: leaguePhase, rules: TableRules.order(for: championsLeagueKey))
        }
        return tables
    }

    static func position(of slug: String, leagueCode: String, tables: [String: [TableRow]]) -> Int? {
        tables[leagueCode]?.first { $0.teamSlug == slug }?.position
    }

    /// "3rd in Premier League". Always from the latest computed table for the club's current league.
    static func positionText(slug: String, leagueCode: String, tables: [String: [TableRow]]) -> String {
        let league = LeagueInfo.name(for: leagueCode)
        guard let position = position(of: slug, leagueCode: leagueCode, tables: tables) else { return league }
        let place = Wording.ordinal(position)
        return L("\(place) in \(league)")
    }

    /// The next fixture for a club: the earliest unplayed match from now on.
    static func nextMatch(for slug: String, matches: [MatchRecord], now: Date) -> MatchRecord? {
        let startOfToday = Calendar.current.startOfDay(for: now)
        return matches
            .filter { $0.involves(slug) && !$0.isPlayed && ($0.hasTime ? $0.date >= now.addingTimeInterval(-2 * 3600) : $0.date >= startOfToday) }
            .min { $0.date < $1.date }
    }
}

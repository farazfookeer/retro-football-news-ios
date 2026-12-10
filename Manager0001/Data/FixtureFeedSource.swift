import Foundation

/// Settings for the fixture feed, read from FixtureFeed.json so an address or a club name can be
/// corrected without touching code.
struct FixtureFeedConfig: Codable {
    var base: String
    /// League code ("ENG") or competition ("UCL") to the feed's name for it ("epl").
    var slugs: [String: String]
    /// Club names the app cannot work out from Teams.json: scope, then feed name to team slug.
    var names: [String: [String: String]]

    /// No feed at all: every competition then comes from the open match files.
    static let none = FixtureFeedConfig(base: "", slugs: [:], names: [:])

    static func load(bundle: Bundle = .main) -> FixtureFeedConfig {
        guard let url = bundle.url(forResource: "FixtureFeed", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(FixtureFeedConfig.self, from: data)
        else { return .none }
        return config
    }
}

/// Turns the club names the feed uses ("Man Utd", "Spurs", "Nott'm Forest") into team slugs.
/// League feeds are matched only against that league's clubs. The Champions League is matched against
/// all 96 clubs, and anything that does not match is taken to be a club from another country.
struct FixtureFeedNames {
    private var byLeague: [String: [String: String]] = [:]
    private var everywhere: [String: String] = [:]
    private var overrides: [String: [String: String]] = [:]

    init(teams: [TeamInfo], overrides: [String: [String: String]]) {
        let known = Set(teams.map { $0.slug })
        for (scope, map) in overrides {
            for (name, slug) in map where known.contains(slug) {
                self.overrides[scope, default: [:]][TextFold.key(name)] = slug
            }
        }
        // Formal names first, so an everyday name never displaces one.
        for team in teams {
            for name in [team.matchFileName, team.name, team.shortName] {
                let key = TextFold.key(name)
                byLeague[team.leagueCode, default: [:]][key] = team.slug
                everywhere[key] = team.slug
            }
        }
        for team in teams {
            let classic = [team.classicName, team.classicLongName].compactMap { $0 }
            for name in team.aliases + team.localNames + classic {
                let key = TextFold.key(name)
                if byLeague[team.leagueCode]?[key] == nil { byLeague[team.leagueCode, default: [:]][key] = team.slug }
                if everywhere[key] == nil { everywhere[key] = team.slug }
            }
        }
    }

    func slug(for name: String, context: MatchFileContext) -> String? {
        let key = TextFold.key(name)
        if context.competition == .league, let code = context.leagueCode {
            return overrides[code]?[key] ?? byLeague[code]?[key]
        }
        return overrides[context.competition.rawValue]?[key] ?? everywhere[key]
    }
}

/// Parser for a fixturedownload.com feed: a JSON list with one entry per match, shaped
/// `{ MatchNumber, RoundNumber, DateUtc: "2026-08-21 19:00:00Z", Location, HomeTeam, AwayTeam, Group,
/// HomeTeamScore, AwayTeamScore, Winner }`. Scores are null until the match is played.
///
/// Checked on 2026-12-10 against all five league feeds and the Champions League feed:
///  - Rounds that are not yet scheduled carry one placeholder kick-off for every match in the round
///    (midnight local time in Spain and France, Saturday 15:00 in England). Those are stored as
///    "date only", the same way the open match files mark a time that is not yet known.
///  - Champions League rounds are numbered 1 to 8 for the league phase, then 9 and 10 for the
///    knockout play-off legs, 11 and 12 for the round of 16, 13 and 14 for the quarter-finals,
///    15 and 16 for the semi-finals and 17 for the final.
///  - The feed has no half-time, extra-time or shoot-out scores.
enum FixtureFeedParser {
    private struct Row {
        var round: Int
        var date: Date
        var home: String
        var away: String
        var homeGoals: Int?
        var awayGoals: Int?
        var isPlayed: Bool { homeGoals != nil && awayGoals != nil }
    }

    static func parse(data: Data, context: MatchFileContext, names: FixtureFeedNames) throws -> MatchFileResult {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw MatchFileError.notJSON
        }
        let rows: [Row] = list.compactMap { raw in
            guard let home = (raw["HomeTeam"] as? String)?.trimmingCharacters(in: .whitespaces), !home.isEmpty,
                  let away = (raw["AwayTeam"] as? String)?.trimmingCharacters(in: .whitespaces), !away.isEmpty,
                  let text = raw["DateUtc"] as? String, let date = utcDate(text)
            else { return nil }
            return Row(
                round: (raw["RoundNumber"] as? NSNumber)?.intValue ?? 0,
                date: date, home: home, away: away,
                homeGoals: (raw["HomeTeamScore"] as? NSNumber)?.intValue,
                awayGoals: (raw["AwayTeamScore"] as? NSNumber)?.intValue
            )
        }
        guard !rows.isEmpty else { throw MatchFileError.noMatches }

        var local = Calendar(identifier: .gregorian)
        local.timeZone = TimeZone(identifier: context.timeZoneID) ?? .gmt
        let placeholders = context.competition == .league ? placeholderRounds(rows) : []

        var unmatched: [String] = []
        var records: [MatchRecord] = []
        for row in rows {
            func resolve(_ name: String) -> String {
                if let slug = names.slug(for: name, context: context) { return slug }
                // Every club in a league feed should be in Teams.json. In the Champions League a
                // name that does not match is a club from outside the five leagues.
                if context.competition == .league, !unmatched.contains(name) { unmatched.append(name) }
                return TextFold.slug(name)
            }
            var date = row.date
            var hasTime = true
            let clock = local.dateComponents([.year, .month, .day, .hour, .minute], from: row.date)
            if !row.isPlayed, placeholders.contains(row.round) || (clock.hour == 0 && clock.minute == 0) {
                let day = "\(clock.year ?? 0)-\(clock.month ?? 0)-\(clock.day ?? 0)"
                if let dayOnly = MatchFileParser.kickOff(date: day, time: nil, timeZoneID: context.timeZoneID).0 {
                    date = dayOnly
                    hasTime = false
                }
            }
            let (round, stage) = roundLabel(row.round, competition: context.competition)
            records.append(MatchRecord(
                competition: context.competition.rawValue,
                leagueCode: context.leagueCode,
                season: context.season,
                round: round,
                stage: stage,
                date: date,
                hasTime: hasTime,
                homeSlug: resolve(row.home),
                awaySlug: resolve(row.away),
                homeName: row.home,
                awayName: row.away,
                homeGoals: row.homeGoals,
                awayGoals: row.awayGoals,
                source: MatchSource.fixtureFeed
            ))
        }
        if context.competition != .league {
            MatchFileParser.markTwoLeggedTies(&records)
        }
        return MatchFileResult(name: nil, matches: records, unmatchedNames: unmatched)
    }

    /// League rounds whose unplayed matches all share one kick-off: not yet scheduled. The last round
    /// is left alone because every league really does play its final day at one time.
    private static func placeholderRounds(_ rows: [Row]) -> Set<Int> {
        let lastRound = rows.map { $0.round }.max() ?? 0
        var times: [Int: Set<Date>] = [:]
        var counts: [Int: Int] = [:]
        for row in rows where !row.isPlayed {
            times[row.round, default: []].insert(row.date)
            counts[row.round, default: 0] += 1
        }
        return Set(counts.filter { round, count in
            round != lastRound && count >= 5 && times[round]?.count == 1
        }.keys)
    }

    static func roundLabel(_ number: Int, competition: Competition) -> (round: String, stage: String) {
        if competition == .league {
            return (number > 0 ? "Matchday \(number)" : "League", MatchStage.league)
        }
        switch number {
        case 1...8: return ("League phase MD\(number)", MatchStage.leaguePhase)
        case 9, 10: return ("Knockout play-off", MatchStage.knockout)
        case 11, 12: return ("Round of 16", MatchStage.knockout)
        case 13, 14: return ("Quarter-final", MatchStage.knockout)
        case 15, 16: return ("Semi-final", MatchStage.knockout)
        case 17: return ("Final", MatchStage.knockout)
        default: return ("Champions League", MatchStage.knockout)
        }
    }

    /// "2026-08-21 19:00:00Z" as a date. Read by hand so no shared formatter is needed.
    static func utcDate(_ text: String) -> Date? {
        let numbers = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard numbers.count >= 5 else { return nil }
        let components = DateComponents(year: numbers[0], month: numbers[1], day: numbers[2], hour: numbers[3], minute: numbers[4])
        return SeasonResolver.utcCalendar.date(from: components)
    }
}

/// Downloads fixtures and results from fixturedownload.com: a free feed that needs no key or
/// account and is kept up to date within a day of each match. It is the first choice for the five
/// leagues and the Champions League; the open match files are the fallback.
///
/// Its terms allow personal, non-commercial use and bar redistribution without written permission,
/// so the app credits it on the Sources screen and a public release would need its agreement first.
struct FixtureFeedSource {
    static let displayName = "fixturedownload.com"

    var http: HTTPClient
    var config: FixtureFeedConfig
    var timeout: TimeInterval = 15

    /// The feed address for a competition, or nil if the feed does not carry it (domestic cups).
    func url(for target: MatchFileTarget, season: String) -> URL? {
        let scope = target.competition == .league ? target.leagueCode : target.competition.rawValue
        guard !config.base.isEmpty, let scope, let name = config.slugs[scope] else { return nil }
        // The app's "2026-27" is the feed's "2026".
        return URL(string: "\(config.base)/\(name)-\(season.prefix(4))")
    }

    func load(_ target: MatchFileTarget, season: String, names: FixtureFeedNames) async -> MatchFileOutcome {
        guard let url = url(for: target, season: season) else { return .missing }
        do {
            let response = try await http.get(url, etag: nil, lastModified: nil, timeout: timeout)
            if response.status == 404 { return .missing }
            guard (200..<300).contains(response.status) else {
                return .failed(L("The server answered \(response.status)."))
            }
            let context: MatchFileContext
            if target.competition == .league, let league = LeagueInfo.find(target.leagueCode) {
                context = .league(league, season: season)
            } else {
                context = .cup(target.competition, season: season)
            }
            let result = try FixtureFeedParser.parse(data: response.data, context: context, names: names)
            return .parsed(result, etag: nil, url: url)
        } catch is MatchFileError {
            return .failed(L("The match file could not be read."))
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost || error.code == .dataNotAllowed {
            return .failed(FeedFetcher.offlineMessage)
        } catch {
            return .failed(L("The match file could not be reached."))
        }
    }
}

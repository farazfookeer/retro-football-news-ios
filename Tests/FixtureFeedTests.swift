import Foundation
import Testing
@testable import Manager0001

/// The fixturedownload.com feed: club names, kick-off times, rounds and scores.
@Suite struct FixtureFeedTests {
    private let config = FixtureFeedConfig.load()
    private var names: FixtureFeedNames { FixtureFeedNames(teams: Fixtures.teams, overrides: config.names) }

    private func league(_ code: String) -> MatchFileContext {
        .league(LeagueInfo.find(code)!, season: "2026-27")
    }

    private func row(_ number: Int, round: Int, _ date: String, _ home: String, _ away: String, _ score: (Int, Int)? = nil) -> String {
        let homeScore = score.map { String($0.0) } ?? "null"
        let awayScore = score.map { String($0.1) } ?? "null"
        return "{\"MatchNumber\": \(number), \"RoundNumber\": \(round), \"DateUtc\": \"\(date)\", \"Location\": \"Ground\", \"HomeTeam\": \"\(home)\", \"AwayTeam\": \"\(away)\", \"Group\": null, \"HomeTeamScore\": \(homeScore), \"AwayTeamScore\": \(awayScore), \"Winner\": \"\"}"
    }

    private func feed(_ rows: [String]) -> Data {
        Data("[\(rows.joined(separator: ","))]".utf8)
    }

    /// The club names each league feed used on 2026-12-10.
    private let feedNames: [String: [String]] = [
        "ENG": ["Arsenal", "Aston Villa", "Bournemouth", "Brentford", "Brighton", "Chelsea", "Coventry", "Crystal Palace", "Everton", "Fulham", "Hull", "Ipswich", "Leeds", "Liverpool", "Man City", "Man Utd", "Newcastle", "Nott'm Forest", "Spurs", "Sunderland"],
        "ESP": ["Athletic Club", "Atlético de Madrid", "CA Osasuna", "Celta", "Deportivo Alavés", "Elche CF", "FC Barcelona", "Getafe CF", "Levante UD", "Málaga CF", "R. Racing Club", "RC Deportivo", "RCD Espanyol de Barcelona", "Rayo Vallecano", "Real Betis", "Real Madrid", "Real Sociedad", "Sevilla FC", "Valencia CF", "Villarreal CF"],
        "ITA": ["Atalanta", "Bologna", "Cagliari", "Como", "Fiorentina", "Frosinone", "Genoa", "Internazionale", "Juventus", "Lazio", "Lecce", "Milan", "Monza", "Napoli", "Parma", "Roma", "Sassuolo", "Torino", "Udinese", "Venezia"],
        "GER": ["1. FC Köln", "1. FC Union Berlin", "1. FSV Mainz 05", "Bayer 04 Leverkusen", "Borussia Dortmund", "Borussia Mönchengladbach", "Eintracht Frankfurt", "FC Augsburg", "FC Bayern München", "FC Schalke 04", "Hamburger SV", "RB Leipzig", "SC Paderborn 07", "SV Elversberg", "SV Werder Bremen", "Sport-Club Freiburg", "TSG Hoffenheim", "VfB Stuttgart"],
        "FRA": ["AJ Auxerre", "AS Monaco", "Angers SCO", "ESTAC Troyes", "FC Lorient", "Havre Athletic Club", "LOSC Lille", "Le Mans FC", "OGC Nice", "Olympique Lyonnais", "Olympique de Marseille", "Paris FC", "Paris Saint-Germain", "RC Lens", "RC Strasbourg Alsace", "Stade Brestois 29", "Stade Rennais FC", "Toulouse FC"]
    ]

    @Test func everyLeagueFeedNameMatchesItsOwnClub() {
        let resolver = names
        for (code, list) in feedNames {
            let slugs = list.map { resolver.slug(for: $0, context: league(code)) }
            let missing = zip(list, slugs).filter { $0.1 == nil }.map { $0.0 }
            #expect(missing.isEmpty, "\(code) names with no club: \(missing)")
            // Each name lands on a different club, and together they are the whole league.
            let expected = Set(Fixtures.teams.filter { $0.leagueCode == code }.map { $0.slug })
            #expect(Set(slugs.compactMap { $0 }) == expected, "\(code) does not cover its league")
        }
    }

    @Test func shortNamesAreReadWithinTheirOwnLeague() {
        let resolver = names
        #expect(resolver.slug(for: "Man Utd", context: league("ENG")) == "manchester-united")
        #expect(resolver.slug(for: "Spurs", context: league("ENG")) == "tottenham")
        #expect(resolver.slug(for: "Nott'm Forest", context: league("ENG")) == "nottingham-forest")
        #expect(resolver.slug(for: "Internazionale", context: league("ITA")) == "inter")
        #expect(resolver.slug(for: "Milan", context: league("ITA")) == "ac-milan")
        // A name from another league does not match.
        #expect(resolver.slug(for: "Milan", context: league("ENG")) == nil)
    }

    @Test func aPlayedLeagueMatchKeepsItsScoreAndKickOff() throws {
        let data = feed([
            row(1, round: 1, "2026-08-21 19:00:00Z", "Arsenal", "Coventry", (3, 0)),
            row(145, round: 15, "2026-12-12 15:00:00Z", "Fulham", "Brentford"),
            row(146, round: 15, "2026-12-13 16:30:00Z", "Liverpool", "Leeds")
        ])
        let result = try FixtureFeedParser.parse(data: data, context: league("ENG"), names: names)
        #expect(result.matches.count == 3)
        #expect(result.unmatchedNames.isEmpty)

        let played = result.matches[0]
        #expect(played.homeSlug == "arsenal")
        #expect(played.awaySlug == "coventry")
        #expect(played.homeGoals == 3)
        #expect(played.awayGoals == 0)
        #expect(played.round == "Matchday 1")
        #expect(played.stage == MatchStage.league)
        #expect(played.leagueCode == "ENG")
        #expect(played.source == MatchSource.fixtureFeed)
        #expect(played.date == Fixtures.date("2026-08-21T19:00:00Z"))
        #expect(played.hasTime)

        let fixture = result.matches[2]
        #expect(fixture.homeSlug == "liverpool")
        #expect(fixture.awaySlug == "leeds-united")
        #expect(!fixture.isPlayed)
        #expect(fixture.hasTime)
        #expect(fixture.date == Fixtures.date("2026-12-13T16:30:00Z"))
    }

    @Test func aRoundWithOnePlaceholderKickOffHasNoTimeYet() throws {
        let pairs = [("Arsenal", "Chelsea"), ("Everton", "Fulham"), ("Liverpool", "Leeds"), ("Spurs", "Hull"), ("Brighton", "Ipswich")]
        var rows = pairs.enumerated().map { index, pair in
            row(300 + index, round: 30, "2027-03-20 15:00:00Z", pair.0, pair.1)
        }
        // The final day really is played at one time, so its kick-off is kept.
        rows += pairs.enumerated().map { index, pair in
            row(370 + index, round: 38, "2027-05-23 15:00:00Z", pair.1, pair.0)
        }
        let result = try FixtureFeedParser.parse(data: feed(rows), context: league("ENG"), names: names)

        let unscheduled = result.matches.filter { $0.round == "Matchday 30" }
        #expect(unscheduled.count == 5)
        #expect(unscheduled.allSatisfy { !$0.hasTime && $0.date == Fixtures.date("2027-03-20T12:00:00Z") })

        let finalDay = result.matches.filter { $0.round == "Matchday 38" }
        #expect(finalDay.allSatisfy { $0.hasTime && $0.date == Fixtures.date("2027-05-23T15:00:00Z") })
    }

    @Test func midnightLocalTimeMeansTheDayIsKnownButNotTheTime() throws {
        // 22:00 UTC on 30 April is midnight on 1 May in Paris.
        let data = feed([row(280, round: 31, "2027-04-30 22:00:00Z", "AS Monaco", "RC Lens")])
        let result = try FixtureFeedParser.parse(data: data, context: league("FRA"), names: names)
        #expect(result.matches[0].hasTime == false)
        #expect(result.matches[0].date == Fixtures.date("2027-05-01T12:00:00Z"))
        #expect(result.matches[0].homeSlug == "monaco")
    }

    @Test func aLeagueNameThatMatchesNoClubIsReported() throws {
        let data = feed([row(1, round: 1, "2026-08-22 14:00:00Z", "Wimbledon Wanderers", "Arsenal", (0, 1))])
        let result = try FixtureFeedParser.parse(data: data, context: league("ENG"), names: names)
        #expect(result.unmatchedNames == ["Wimbledon Wanderers"])
        #expect(result.matches[0].homeSlug == "wimbledon-wanderers")
    }

    @Test func championsLeagueRoundsAndClubsAreRead() throws {
        let data = feed([
            row(100, round: 6, "2026-12-09 20:00:00Z", "Arsenal", "Real Madrid", (2, 4)),
            row(101, round: 6, "2026-12-09 17:45:00Z", "S. Bratislava", "Shakhtar", (0, 3)),
            row(102, round: 6, "2026-12-08 20:00:00Z", "Paris", "B. Dortmund", (1, 1)),
            row(103, round: 6, "2026-12-08 20:00:00Z", "Atleti", "Man City", (0, 0)),
            row(160, round: 11, "2027-03-09 20:00:00Z", "Inter", "Liverpool", (1, 0)),
            row(168, round: 12, "2027-03-16 20:00:00Z", "Liverpool", "Inter", (3, 1)),
            row(189, round: 17, "2027-05-29 16:00:00Z", "Liverpool", "Porto")
        ])
        let context = MatchFileContext.cup(.championsLeague, season: "2026-27")
        let result = try FixtureFeedParser.parse(data: data, context: context, names: names)
        let matches = result.matches

        #expect(matches[0].round == "League phase MD6")
        #expect(matches[0].stage == MatchStage.leaguePhase)
        #expect(matches[0].competition == Competition.championsLeague.rawValue)
        #expect(matches[0].leagueCode == nil)
        #expect(matches[0].homeSlug == "arsenal")
        #expect(matches[0].awaySlug == "real-madrid")

        // Clubs from outside the five leagues get a slug from their name and are not reported.
        #expect(matches[1].homeSlug == "s-bratislava")
        #expect(matches[1].awayName == "Shakhtar")
        #expect(result.unmatchedNames.isEmpty)

        // UEFA's short names.
        #expect(matches[2].homeSlug == "psg")
        #expect(matches[2].awaySlug == "dortmund")
        #expect(matches[3].homeSlug == "atletico-madrid")
        #expect(matches[3].awaySlug == "manchester-city")

        // A two-legged tie: legs numbered, aggregate on the second leg with its home side first.
        #expect(matches[4].round == "Round of 16")
        #expect(matches[4].stage == MatchStage.knockout)
        #expect(matches[4].leg == 1)
        #expect(matches[5].leg == 2)
        #expect(matches[5].aggregate == "3-2")

        #expect(matches[6].round == "Final")
        #expect(matches[6].leg == 0)
    }

    @Test func somethingThatIsNotAFeedIsRejected() {
        #expect(throws: MatchFileError.notJSON) {
            try FixtureFeedParser.parse(data: Data("<html>Not found</html>".utf8), context: league("ENG"), names: names)
        }
        #expect(throws: MatchFileError.noMatches) {
            try FixtureFeedParser.parse(data: Data("[]".utf8), context: league("ENG"), names: names)
        }
    }

    @Test func feedAddressesUseTheSeasonStartYear() {
        let source = FixtureFeedSource(http: MockHTTPClient(), config: config)
        let english = MatchFileSource.leagueTarget(LeagueInfo.find("ENG")!, season: "2026-27")
        #expect(source.url(for: english, season: "2026-27")?.absoluteString == "https://fixturedownload.com/feed/json/epl-2026")
        let europe = MatchFileSource.cupTarget(.championsLeague, season: "2026-27")
        #expect(source.url(for: europe, season: "2026-27")?.absoluteString == "https://fixturedownload.com/feed/json/champions-league-2026")
        // Domestic cups are not on the feed.
        #expect(source.url(for: MatchFileSource.cupTarget(.faCup, season: "2026-27"), season: "2026-27") == nil)
        #expect(FixtureFeedSource(http: MockHTTPClient(), config: .none).url(for: english, season: "2026-27") == nil)
    }

    @Test func aFeedWithSeveralOverdueScoresCountsAsBehind() {
        let now = Fixtures.date("2026-12-10T19:00:00Z")
        func unplayed(_ index: Int, daysAgo: Double) -> MatchRecord {
            var record = Fixtures.match("home-\(index)", nil, nil, "away-\(index)")
            record.date = now.addingTimeInterval(-daysAgo * 86_400)
            record.source = MatchSource.fixtureFeed
            return record
        }
        // Two postponed matches are normal.
        #expect(!RefreshPipeline.feedIsBehind((0..<2).map { unplayed($0, daysAgo: 4) }, now: now))
        // A whole weekend without scores is not.
        #expect(RefreshPipeline.feedIsBehind((0..<8).map { unplayed($0, daysAgo: 4) }, now: now))
        // A day and a half without scores counts too.
        #expect(RefreshPipeline.feedIsBehind((0..<8).map { unplayed($0, daysAgo: 1.5) }, now: now))
        // Last night's matches and long-postponed ones do not count.
        #expect(!RefreshPipeline.feedIsBehind((0..<8).map { unplayed($0, daysAgo: 0.5) }, now: now))
        #expect(!RefreshPipeline.feedIsBehind((0..<8).map { unplayed($0, daysAgo: 30) }, now: now))
    }
}

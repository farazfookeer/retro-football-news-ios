import Foundation
import Testing
@testable import Manager0001

@Suite struct MatchFileParserTests {
    private let england = MatchFileContext.league(LeagueInfo.find("ENG")!, season: "2026-27")
    private let championsLeague = MatchFileContext.cup(.championsLeague, season: "2026-27")

    private func parse(_ json: String, _ context: MatchFileContext) throws -> MatchFileResult {
        try MatchFileParser.parse(data: Data(json.utf8), context: context, directory: Fixtures.directory)
    }

    @Test func leagueFileGivesPlayedAndUnplayedMatches() throws {
        let json = """
        {"name": "English Premier League 2026/27", "matches": [
          {"round": "Matchday 1", "date": "2026-08-21", "time": "20:00", "team1": "Arsenal FC", "team2": "Coventry City FC", "score": {"ht": [2, 0], "ft": [3, 0]}},
          {"round": "Matchday 3", "date": "2026-09-05", "time": "15:00", "team1": "Nottingham Forest FC", "team2": "Tottenham Hotspur FC", "score": [0, 0]},
          {"round": "Matchday 20", "date": "2027-01-02", "team1": "Liverpool FC", "team2": "Leeds United FC"}
        ]}
        """
        let result = try parse(json, england)
        #expect(result.name == "English Premier League 2026/27")
        #expect(result.matches.count == 3)
        #expect(result.unmatchedNames.isEmpty)

        let first = result.matches[0]
        #expect(first.homeSlug == "arsenal")
        #expect(first.awaySlug == "coventry")
        #expect(first.homeGoals == 3)
        #expect(first.awayGoals == 0)
        #expect(first.halfTime == "2-0")
        #expect(first.round == "Matchday 1")
        #expect(first.leagueCode == "ENG")
        #expect(first.stage == MatchStage.league)
        // 20:00 in London in August is 19:00 UTC.
        #expect(first.hasTime)
        #expect(first.date == Fixtures.date("2026-08-21T19:00:00Z"))

        // A bare [h, a] score is also a result.
        #expect(result.matches[1].homeGoals == 0)
        #expect(result.matches[1].isPlayed)

        // No time published: date-only, stored at noon UTC, and not played.
        let later = result.matches[2]
        #expect(!later.hasTime)
        #expect(later.date == Fixtures.date("2027-01-02T12:00:00Z"))
        #expect(!later.isPlayed)
        #expect(later.key == "ENG|2026-27|2027-01-02|liverpool|leeds-united")
    }

    @Test func unknownLeagueNamesAreReported() throws {
        let json = """
        {"matches": [{"round": "Matchday 1", "date": "2026-08-21", "team1": "Liverpool FC", "team2": "Newtown Wanderers"}]}
        """
        let result = try parse(json, england)
        #expect(result.unmatchedNames == ["Newtown Wanderers"])
        #expect(result.matches[0].awaySlug == "newtown-wanderers")
        #expect(result.matches[0].awayName == "Newtown Wanderers")
    }

    @Test func leaguePhaseRoundsAndCountrySuffixes() throws {
        let json = """
        {"name": "UEFA Champions League 2026/27", "matches": [
          {"round": "League, Matchday 6", "date": "2026-12-09", "time": "21:00", "team1": "FC Porto (POR)", "team2": "Liverpool FC (ENG)", "score": {"ht": [1, 0], "ft": [2, 0]}},
          {"round": "League, Matchday 6", "date": "2026-12-09", "time": "18:45", "team1": "Real Madrid CF (ESP)", "team2": "Celtic FC (SCO)", "score": {}}
        ]}
        """
        let result = try parse(json, championsLeague)
        let porto = result.matches[0]
        #expect(porto.competition == "UCL")
        #expect(porto.leagueCode == nil)
        #expect(porto.round == "League phase MD6")
        #expect(porto.stage == MatchStage.leaguePhase)
        #expect(porto.homeSlug == "porto")
        #expect(porto.homeName == "FC Porto")
        #expect(porto.awaySlug == "liverpool")
        // 21:00 Central European Time in December is 20:00 UTC.
        #expect(porto.date == Fixtures.date("2026-12-09T20:00:00Z"))
        // An empty score object means not played yet.
        #expect(!result.matches[1].isPlayed)
        #expect(result.matches[1].homeSlug == "real-madrid")
        // Clubs from outside the five leagues are expected to be unknown and are not reported.
        #expect(result.unmatchedNames.isEmpty)
    }

    @Test func unknownTopFiveClubInTheChampionsLeagueIsReported() throws {
        let json = """
        {"matches": [{"round": "League, Matchday 1", "date": "2026-09-15", "team1": "Girona FC (ESP)", "team2": "FC Porto (POR)"}]}
        """
        let result = try parse(json, championsLeague)
        #expect(result.unmatchedNames == ["Girona FC"])
    }

    @Test func twoLeggedTieShowsAggregateOnTheSecondLeg() throws {
        let json = """
        {"matches": [
          {"round": "Playoffs, Matchday 1", "date": "2027-02-16", "time": "21:00", "team1": "Celtic FC (SCO)", "team2": "FC Internazionale Milano (ITA)", "score": {"ht": [0, 1], "ft": [1, 2]}},
          {"round": "Playoffs, Matchday 2", "date": "2027-02-23", "time": "21:00", "team1": "FC Internazionale Milano (ITA)", "team2": "Celtic FC (SCO)", "score": {"ht": [1, 0], "ft": [1, 1]}}
        ]}
        """
        let result = try parse(json, championsLeague)
        let first = result.matches[0]
        let second = result.matches[1]
        #expect(first.round == "Knockout play-off")
        #expect(first.stage == MatchStage.knockout)
        #expect(first.leg == 1)
        #expect(first.aggregate == nil)
        #expect(first.roundLabel == "Knockout play-off 1st leg")
        #expect(second.leg == 2)
        // Home side of the second leg first: Inter 1+2, Celtic 1+1.
        #expect(second.aggregate == "3-2")
        #expect(second.roundLabel == "Knockout play-off 2nd leg")
        #expect(second.extrasNote(homeName: "Inter", awayName: "Celtic") == "agg 3-2")
    }

    @Test func extraTimeAndPenalties() throws {
        let json = """
        {"matches": [
          {"round": "Finals, Round of 16", "date": "2027-03-09", "time": "21:00", "team1": "Paris Saint-Germain FC (FRA)", "team2": "Liverpool FC (ENG)", "score": {"ht": [0, 0], "ft": [1, 0]}},
          {"round": "Finals, Round of 16", "date": "2027-03-16", "time": "21:00", "team1": "Liverpool FC (ENG)", "team2": "Paris Saint-Germain FC (FRA)", "score": {"ht": [1, 0], "ft": [1, 0], "et": [1, 0], "p": [6, 5]}},
          {"round": "Finals, Final", "date": "2027-06-05", "time": "21:00", "team1": "Liverpool FC (ENG)", "team2": "Real Madrid CF (ESP)", "score": {"ft": [2, 2], "et": [3, 3], "p": [3, 4]}}
        ]}
        """
        let result = try parse(json, championsLeague)
        let secondLeg = result.matches[1]
        #expect(secondLeg.round == "Round of 16")
        #expect(secondLeg.homeGoals == 1)
        #expect(secondLeg.extraTime == "1-0 aet")
        #expect(secondLeg.penalties == "6-5")
        #expect(secondLeg.aggregate == "1-1")
        #expect(secondLeg.outcome(for: "liverpool") == "W")
        #expect(secondLeg.extrasNote(homeName: "Liverpool", awayName: "Paris SG") == "1-0 aet, Liverpool won 6-5 on pens, agg 1-1")

        let final = result.matches[2]
        #expect(final.round == "Final")
        #expect(final.leg == 0)
        #expect(final.extraTime == "3-3 aet")
        #expect(final.penalties == "3-4")
        #expect(final.outcome(for: "liverpool") == "L")
        #expect(final.extrasNote(homeName: "Liverpool", awayName: "Real Madrid") == "3-3 aet, Real Madrid won 4-3 on pens")
    }

    @Test func domesticCupRoundsAreKnockout() throws {
        let json = """
        {"matches": [
          {"round": "Quarterfinals", "date": "2027-03-13", "time": "17:30", "team1": "Liverpool FC", "team2": "Wrexham AFC", "score": {"ft": [3, 1]}},
          {"round": "Round 3", "date": "2027-01-09", "team1": "Arsenal FC", "team2": "Hull City AFC"}
        ]}
        """
        let result = try parse(json, MatchFileContext.cup(.faCup, season: "2026-27"))
        #expect(result.matches[0].round == "Quarter-final")
        #expect(result.matches[0].stage == MatchStage.knockout)
        #expect(result.matches[0].competition == "FA_CUP")
        #expect(result.matches[0].awaySlug == "wrexham")
        #expect(result.matches[1].round == "Round 3")
        // Lower-division clubs in cup files are not reported as unmatched.
        #expect(result.unmatchedNames.isEmpty)
    }

    @Test func badDataThrows() {
        #expect(throws: MatchFileError.notJSON) {
            _ = try MatchFileParser.parse(data: Data("<html>".utf8), context: england, directory: Fixtures.directory)
        }
        #expect(throws: MatchFileError.noMatches) {
            _ = try MatchFileParser.parse(data: Data("{\"name\": \"x\"}".utf8), context: england, directory: Fixtures.directory)
        }
    }

    @Test func everyBundledClubHasAMatchFileNameThatResolves() {
        #expect(Fixtures.teams.count == 96)
        for team in Fixtures.teams {
            #expect(Fixtures.directory.slug(forFileName: team.matchFileName) == team.slug)
        }
    }
}

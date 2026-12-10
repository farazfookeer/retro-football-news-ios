import Foundation
import Testing
@testable import Manager0001

@Suite struct MatchMergerTests {
    private func open(_ home: String, _ away: String, at date: String, hasTime: Bool = true, goals: (Int, Int)? = nil) -> MatchRecord {
        MatchRecord(
            competition: "LEAGUE", leagueCode: "ENG", season: "2026-27", round: "Matchday 10", stage: MatchStage.league,
            date: Fixtures.date(date), hasTime: hasTime, homeSlug: home, awaySlug: away, homeName: home, awayName: away,
            homeGoals: goals?.0, awayGoals: goals?.1, source: MatchSource.openFootball
        )
    }

    private func calendar(_ home: String, _ away: String, at date: String, competition: String = "LEAGUE", goals: (Int, Int)? = nil) -> MatchRecord {
        MatchRecord(
            competition: competition, leagueCode: competition == "LEAGUE" ? "ENG" : nil, season: "2026-27", round: "League",
            stage: MatchStage.league, date: Fixtures.date(date), hasTime: true, homeSlug: home, awaySlug: away,
            homeName: home, awayName: away, homeGoals: goals?.0, awayGoals: goals?.1, source: MatchSource.clubCalendar
        )
    }

    @Test func calendarKickOffTimeWinsAndOpenScoreWins() {
        // openfootball still lists Saturday 15:00; the club calendar has the TV move to Sunday 16:30.
        let file = open("liverpool", "leeds-united", at: "2026-11-07T15:00:00Z", goals: (2, 1))
        let club = calendar("liverpool", "leeds-united", at: "2026-11-08T16:30:00Z", goals: (9, 9))
        let merged = MatchMerger.merge(open: [file], calendar: [club])
        #expect(merged.count == 1)
        #expect(merged[0].date == Fixtures.date("2026-11-08T16:30:00Z"))
        #expect(merged[0].homeGoals == 2)
        #expect(merged[0].awayGoals == 1)
        #expect(merged[0].source == MatchSource.openFootball)
        #expect(merged[0].round == "Matchday 10")
    }

    @Test func calendarFillsInATimeTheFileDoesNotHave() {
        let file = open("liverpool", "leeds-united", at: "2026-11-07T12:00:00Z", hasTime: false)
        let club = calendar("liverpool", "leeds-united", at: "2026-11-07T17:30:00Z")
        let merged = MatchMerger.merge(open: [file], calendar: [club])
        #expect(merged.count == 1)
        #expect(merged[0].hasTime)
        #expect(merged[0].date == Fixtures.date("2026-11-07T17:30:00Z"))
    }

    @Test func calendarScoreIsUsedOnlyWhenTheFileHasNone() {
        let file = open("liverpool", "leeds-united", at: "2026-11-07T15:00:00Z")
        let club = calendar("liverpool", "leeds-united", at: "2026-11-07T15:00:00Z", goals: (3, 0))
        let merged = MatchMerger.merge(open: [file], calendar: [club])
        #expect(merged[0].homeGoals == 3)
    }

    @Test func matchesMoreThanADayApartStaySeparate() {
        let file = open("liverpool", "leeds-united", at: "2026-11-07T15:00:00Z")
        let cupTie = calendar("liverpool", "leeds-united", at: "2027-01-09T15:00:00Z", competition: "FA_CUP")
        let merged = MatchMerger.merge(open: [file], calendar: [cupTie])
        #expect(merged.count == 2)
        #expect(merged[1].source == MatchSource.clubCalendar)
    }

    @Test func reverseFixtureIsADifferentMatch() {
        let file = open("liverpool", "leeds-united", at: "2026-11-07T15:00:00Z")
        let away = calendar("leeds-united", "liverpool", at: "2026-11-07T15:00:00Z")
        #expect(MatchMerger.merge(open: [file], calendar: [away]).count == 2)
    }

    @Test func calendarOnlyCompetitionIsAdded() {
        let european = calendar("porto", "liverpool", at: "2026-12-09T20:00:00Z", competition: "UCL")
        let merged = MatchMerger.merge(open: [], calendar: [european])
        #expect(merged.count == 1)
        #expect(merged[0].competition == "UCL")
    }

    @Test func twoClubCalendarsListingTheSameMatchGiveOneRow() {
        let a = calendar("liverpool", "chelsea", at: "2026-12-05T15:00:00Z")
        let b = calendar("liverpool", "chelsea", at: "2026-12-05T15:00:00Z")
        #expect(MatchMerger.dedupeCalendar([a, b]).count == 1)
    }
}

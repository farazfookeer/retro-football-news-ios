import Foundation
import Testing
@testable import Manager0001

@Suite struct ICSParserTests {
    private let calendar = """
    BEGIN:VCALENDAR\r
    VERSION:2.0\r
    X-WR-TIMEZONE:Europe/London\r
    BEGIN:VEVENT\r
    DTSTART:20261122T163000Z\r
    SUMMARY:Liverpool vs Man Utd - Premier League\r
    LOCATION:Anfield\\, Liverpool\r
    DESCRIPTION:Liverpool vs Man Utd - Premier League.\\n\\nAll dates subject to\r
      change.\r
    END:VEVENT\r
    BEGIN:VEVENT\r
    DTSTART:20261125T200000Z\r
    SUMMARY:Sporting vs Man Utd - UEFA Champions League\r
    END:VEVENT\r
    BEGIN:VEVENT\r
    DTSTART:20270417T140000Z\r
    SUMMARY:Brighton & Hove Albion\r
    LOCATION:Away\r
    DESCRIPTION:Premier League\r
    END:VEVENT\r
    BEGIN:VEVENT\r
    DTSTART:20270321T150000Z\r
    SUMMARY:Carabao Cup Final\r
    DESCRIPTION:Carabao Cup\r
    END:VEVENT\r
    BEGIN:VEVENT\r
    DTSTART;TZID=Europe/Rome:20261219T180000\r
    SUMMARY: AC Milan - Como [Serie A] TBC\r
    END:VEVENT\r
    BEGIN:VEVENT\r
    DTSTART;VALUE=DATE:20270109\r
    SUMMARY:Man Utd v Wrexham (H)\r
    DESCRIPTION:FA Cup\r
    END:VEVENT\r
    BEGIN:VEVENT\r
    DTSTART:20261205T163500Z\r
    SUMMARY:Man Utd 2-1 Coventry - Premier League\r
    END:VEVENT\r
    END:VCALENDAR\r
    """

    @Test func readsTheSummaryStylesClubsUse() {
        let fixtures = ICSParser.parse(calendar)
        #expect(fixtures.count == 6)

        let derby = fixtures[0]
        #expect(derby.homeName == "Liverpool")
        #expect(derby.awayName == "Man Utd")
        #expect(derby.competitionText == "Premier League")
        #expect(derby.start == Fixtures.date("2026-11-22T16:30:00Z"))
        #expect(derby.hasTime)

        #expect(fixtures[1].competitionText == "UEFA Champions League")

        // Opponent-only summary with the venue in LOCATION.
        let brighton = fixtures[2]
        #expect(brighton.opponentOnly == "Brighton & Hove Albion")
        #expect(brighton.ownerIsHome == false)
        #expect(brighton.competitionText == "Premier League")

        // "Carabao Cup Final" names no clubs, so it is not a fixture.
        #expect(!fixtures.contains { $0.summary == "Carabao Cup Final" })

        // Brackets carry the competition, "TBC" means the time is not confirmed, TZID is honoured.
        let milan = fixtures[3]
        #expect(milan.homeName == "AC Milan")
        #expect(milan.awayName == "Como")
        #expect(milan.competitionText == "Serie A")
        #expect(!milan.hasTime)
        #expect(milan.start == Fixtures.date("2026-12-19T17:00:00Z"))

        // Date-only events have no kick-off time.
        let cup = fixtures[4]
        #expect(cup.homeName == "Man Utd")
        #expect(cup.awayName == "Wrexham")
        #expect(!cup.hasTime)
        #expect(cup.competitionText == "FA Cup")

        // A score in the title is read as a result.
        let played = fixtures[5]
        #expect(played.homeName == "Man Utd")
        #expect(played.awayName == "Coventry")
        #expect(played.homeGoals == 2)
        #expect(played.awayGoals == 1)
        #expect(played.competitionText == "Premier League")
    }

    @Test func unfoldsContinuationLinesAndUnescapesText() {
        let events = ICSParser.events(in: calendar)
        #expect(events[0].properties["LOCATION"] == "Anfield, Liverpool")
        #expect(events[0].properties["DESCRIPTION"]?.contains("subject to change.") == true)
    }

    @Test func mapsCompetitionNames() {
        #expect(ICSParser.competition(from: "UEFA Champions League", leagueCode: "ENG") == .championsLeague)
        #expect(ICSParser.competition(from: "Carabao Cup", leagueCode: "ENG") == .eflCup)
        #expect(ICSParser.competition(from: "Emirates FA Cup", leagueCode: "ENG") == .faCup)
        #expect(ICSParser.competition(from: "Copa del Rey", leagueCode: "ESP") == .copaDelRey)
        #expect(ICSParser.competition(from: "Coppa Italia", leagueCode: "ITA") == .coppaItalia)
        #expect(ICSParser.competition(from: "DFB-Pokal", leagueCode: "GER") == .dfbPokal)
        #expect(ICSParser.competition(from: "Coupe de France", leagueCode: "FRA") == .coupeDeFrance)
        #expect(ICSParser.competition(from: "Serie A", leagueCode: "ITA") == .league)
        #expect(ICSParser.competition(from: "Europa League", leagueCode: "ITA") == .other)
        #expect(ICSParser.competition(from: "Pre-season friendly", leagueCode: "ENG") == nil)
    }

    @Test func turnsACalendarIntoMatchRecordsForItsClub() {
        let owner = Fixtures.team("manchester-united")
        let records = ClubCalendarSource.records(icsText: calendar, owner: owner, season: "2026-27", directory: Fixtures.directory)
        // The Milan event does not involve the calendar's owner and is skipped.
        #expect(records.count == 5)
        #expect(records.allSatisfy { $0.source == MatchSource.clubCalendar && $0.involves("manchester-united") })

        let derby = records[0]
        #expect(derby.homeSlug == "liverpool")
        #expect(derby.awaySlug == "manchester-united")
        #expect(derby.competition == "LEAGUE")
        #expect(derby.leagueCode == "ENG")

        let sporting = records[1]
        #expect(sporting.competition == "UCL")
        #expect(sporting.homeSlug == "sporting")
        #expect(sporting.homeName == "Sporting")

        // The opponent-only event becomes an away match for the owner.
        let brighton = records[2]
        #expect(brighton.homeSlug == "brighton")
        #expect(brighton.awaySlug == "manchester-united")

        #expect(records[3].competition == "FA_CUP")
        #expect(records[4].homeGoals == 2)
        #expect(records[4].isPlayed)
    }

    @Test func eventsFromOtherSeasonsAreIgnored() {
        let old = """
        BEGIN:VEVENT
        DTSTART:20250810T140000Z
        SUMMARY:Chelsea v Manchester United
        DESCRIPTION:Premier League
        END:VEVENT
        """
        let records = ClubCalendarSource.records(icsText: old, owner: Fixtures.team("chelsea"), season: "2026-27", directory: Fixtures.directory)
        #expect(records.isEmpty)
    }

    @Test func webcalAddressesBecomeHTTPS() {
        #expect(ClubCalendarSource.url(from: "webcal://calendar.example.com/a.ics")?.absoluteString == "https://calendar.example.com/a.ics")
        #expect(ClubCalendarSource.url(from: "  https://www.example.com/x.ics ")?.host == "www.example.com")
        #expect(ClubCalendarSource.url(from: "not a url") == nil)
        #expect(ClubCalendarSource.url(from: "") == nil)
    }
}

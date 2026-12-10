import Foundation
import Testing
@testable import Manager0001

@Suite struct SeasonResolverTests {
    @Test func decemberBelongsToTheSeasonThatStartedInSummer() {
        #expect(SeasonResolver.season(for: Fixtures.date("2026-12-10T12:00:00Z")) == "2026-27")
    }

    @Test func seasonsTurnOverOnTheFirstOfJuly() {
        #expect(SeasonResolver.season(for: Fixtures.date("2027-06-30T12:00:00Z")) == "2026-27")
        #expect(SeasonResolver.season(for: Fixtures.date("2027-07-01T12:00:00Z")) == "2027-28")
        #expect(SeasonResolver.season(for: Fixtures.date("2026-01-15T12:00:00Z")) == "2025-26")
    }

    @Test func centuryRollOverKeepsTwoDigits() {
        #expect(SeasonResolver.season(for: Fixtures.date("2099-09-01T12:00:00Z")) == "2099-00")
    }

    @Test func boundsCoverJulyToJune() {
        #expect(SeasonResolver.contains(Fixtures.date("2026-08-21T19:00:00Z"), season: "2026-27"))
        #expect(SeasonResolver.contains(Fixtures.date("2027-05-30T15:00:00Z"), season: "2026-27"))
        #expect(!SeasonResolver.contains(Fixtures.date("2026-05-30T15:00:00Z"), season: "2026-27"))
        #expect(!SeasonResolver.contains(Fixtures.date("2027-08-01T15:00:00Z"), season: "2026-27"))
    }

    @Test func nextRefreshTimeIsTheNextOfTheTwoDailySlots() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        let noon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let evening = RefreshScheduler.nextRefreshDate(after: noon, morningMinutes: 405, eveningMinutes: 1125, calendar: calendar)
        #expect(calendar.component(.hour, from: evening) == 18)
        #expect(calendar.component(.minute, from: evening) == 45)
        let late = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 23))!
        let morning = RefreshScheduler.nextRefreshDate(after: late, morningMinutes: 405, eveningMinutes: 1125, calendar: calendar)
        #expect(calendar.component(.day, from: morning) == 11)
        #expect(calendar.component(.hour, from: morning) == 6)
    }
}

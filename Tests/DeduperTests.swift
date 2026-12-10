import Foundation
import Testing
@testable import Manager0001

@Suite struct DeduperTests {
    private let now = Fixtures.date("2026-12-10T12:00:00Z")

    private func draft(_ title: String, _ link: String, _ source: String, hoursAgo: Double, kind: String = NewsKind.news, teams: [String] = ["liverpool"]) -> NewsDraft {
        Fixtures.draft(title, link: link, source: source, hoursAgo: hoursAgo, kind: kind, teams: teams, now: now)
    }

    @Test func sameLinkIsOneStoryAndTeamsAreMerged() {
        let a = draft("Five forgotten players who should move", "https://example.com/five", "The Guardian", hoursAgo: 2, teams: ["liverpool"])
        let b = draft("Five forgotten players who should move", "https://example.com/five", "The Guardian", hoursAgo: 2, teams: ["chelsea"])
        let kept = Deduper.dedupe([a, b])
        #expect(kept.count == 1)
        #expect(kept[0].teamSlugs == ["liverpool", "chelsea"])
        // The same publisher twice is not a second source.
        #expect(kept[0].alsoReportedBy.isEmpty)
    }

    @Test func trackingParametersDoNotMakeADifferentLink() {
        let a = draft("Emery signs new deal", "https://www.bbc.co.uk/sport/football/articles/abc?at_medium=RSS&at_campaign=rss", "BBC Sport", hoursAgo: 3)
        let b = draft("Emery signs new deal", "https://www.bbc.co.uk/sport/football/articles/abc?utm_source=x", "BBC Sport", hoursAgo: 1)
        let kept = Deduper.dedupe([a, b])
        #expect(kept.count == 1)
        #expect(kept[0].link == "https://www.bbc.co.uk/sport/football/articles/abc")
        #expect(Deduper.normaliseLink("https://example.com/a?id=7&utm_medium=rss") == "https://example.com/a?id=7")
    }

    @Test func similarTitlesKeepTheEarliestAndRecordTheOthers() {
        let early = draft("Frimpong linked with Juventus switch in January", "https://sky.example/1", "Sky Sports", hoursAgo: 30, kind: NewsKind.gossip)
        let later = draft("Frimpong linked with a Juventus switch in January", "https://gazzetta.example/2", "La Gazzetta dello Sport", hoursAgo: 20)
        let latest = draft("Frimpong linked with Juventus switch in January!", "https://tuttosport.example/3", "Tuttosport", hoursAgo: 10, teams: ["juventus"])
        let kept = Deduper.dedupe([latest, later, early])
        #expect(kept.count == 1)
        #expect(kept[0].link == "https://sky.example/1")
        #expect(kept[0].source == "Sky Sports")
        #expect(kept[0].alsoReportedBy == ["La Gazzetta dello Sport", "Tuttosport"])
        #expect(kept[0].teamSlugs == ["liverpool", "juventus"])
        #expect(kept[0].kind == NewsKind.gossip)
    }

    @Test func differentStoriesStayApart() {
        let a = draft("Liverpool beaten 2-0 at home by Chelsea", "https://example.com/a", "BBC Sport", hoursAgo: 5)
        let b = draft("Liverpool beaten 2-0 away by Porto", "https://example.com/b", "BBC Sport", hoursAgo: 4)
        let c = draft("Arsenal go top after late winner at Fulham", "https://example.com/c", "Sky Sports", hoursAgo: 3)
        #expect(Deduper.dedupe([a, b, c]).count == 3)
    }

    @Test func overlapMustBeAboveEightyPerCent() {
        let a = Deduper.titleTokens("one two three four five")
        #expect(Deduper.similarity(a, Deduper.titleTokens("one two three four five")) == 1)
        // Four of six shared tokens: 0.67, not a duplicate.
        #expect(Deduper.similarity(a, Deduper.titleTokens("one two three four six")) < Deduper.threshold)
        // Exactly 0.8 is not above the threshold.
        let b = Deduper.titleTokens("aa bb cc dd")
        #expect(Deduper.similarity(b, Deduper.titleTokens("aa bb cc dd ee")) == 0.8)
        let x = draft("aa bb cc dd", "https://example.com/x", "A", hoursAgo: 2)
        let y = draft("aa bb cc dd ee", "https://example.com/y", "B", hoursAgo: 1)
        #expect(Deduper.dedupe([x, y]).count == 2)
    }

    @Test func aStoredStoryAbsorbsALaterCopy() {
        var stored = draft("Inter monitoring Ligue 1 striker, reports say", "https://example.com/stored", "The Guardian", hoursAgo: 6)
        stored.alsoReportedBy = ["Tuttosport"]
        let fresh = draft("Inter monitoring Ligue 1 striker reports say", "https://example.com/fresh", "Sky Sports", hoursAgo: 1)
        let kept = Deduper.dedupe([stored, fresh])
        #expect(kept.count == 1)
        #expect(kept[0].link == "https://example.com/stored")
        #expect(kept[0].alsoReportedBy == ["Tuttosport", "Sky Sports"])
    }
}

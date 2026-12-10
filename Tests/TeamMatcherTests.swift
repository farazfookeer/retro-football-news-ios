import Foundation
import Testing
@testable import Manager0001

@Suite struct TeamMatcherTests {
    private let matcher = TeamMatcher(teams: Fixtures.teams)
    private let general = Fixtures.feed(scope: "league", league: "ENG")

    private func match(_ title: String, summary: String = "", feed: FeedRef?) -> [String] {
        matcher.match(title: title, summary: summary, feed: feed)
    }

    @Test func matchesModernNamesAndAliases() {
        #expect(match("Liverpool beaten 2-0 at home by Chelsea", feed: general).sorted() == ["chelsea", "liverpool"])
        #expect(match("Man Utd unlikely to get replacement", feed: general) == ["manchester-united"])
        #expect(match("Spurs and Nott'm Forest share the points", feed: general).sorted() == ["nottingham-forest", "tottenham"])
        #expect(match("Report", summary: "LFC confirm the deal.", feed: general) == ["liverpool"])
    }

    @Test func classicOnlyNamesAreNotUsedForNews() {
        // "M'gladbach" is listed as an alias, but a classic long name such as "Calcio Como" style
        // spellings never reach the matcher unless they are aliases.
        #expect(match("Parma AC win again", feed: nil).isEmpty)
    }

    @Test func longestNameWinsSoInterMilanIsNotMilan() {
        #expect(match("Inter Milan beat Juventus", feed: nil).sorted() == ["inter", "juventus"])
        #expect(match("AC Milan held by Inter Milan", feed: nil).sorted() == ["ac-milan", "inter"])
        #expect(match("Milan sign defender", feed: nil) == ["ac-milan"])
        #expect(match("Atlético Madrid face Real Madrid", feed: nil).sorted() == ["atletico-madrid", "real-madrid"])
        #expect(match("Paris FC stun Paris Saint-Germain", feed: nil).sorted() == ["paris-fc", "psg"])
    }

    @Test func accentsDoNotMatterButCaseDoes() {
        #expect(match("Atletico Madrid y Malaga CF empatan", feed: nil).sorted() == ["atletico-madrid", "malaga"])
        #expect(match("Bayern Munchen gewinnt", feed: nil) == ["bayern"])
        // Ordinary words that happen to spell a club name in another case are ignored.
        #expect(match("how to watch arsenal of talent", feed: nil).isEmpty)
    }

    @Test func wholeWordsOnly() {
        #expect(match("Evertonians gather at the dock", feed: general).isEmpty)
        #expect(match("Everton's new ground opens", feed: general) == ["everton"])
    }

    @Test func nicknamesOnlyCountInsideTheClubsOwnFeeds() {
        let liverpoolFeed = Fixtures.feed(scope: "team", team: "liverpool", league: "ENG")
        let forestFeed = Fixtures.feed(scope: "team", team: "nottingham-forest", league: "ENG")
        #expect(match("Reds monitoring Serie A defender", feed: general).isEmpty)
        #expect(match("Reds monitoring Serie A defender", feed: liverpoolFeed) == ["liverpool"])
        // In another club's feed "Reds" is not Liverpool.
        #expect(!match("Reds held at the City Ground", feed: forestFeed).contains("liverpool"))
    }

    @Test func everydayShortNamesOnlyCountInTheClubsOwnLeagueFeeds() {
        let ligue1 = Fixtures.feed(scope: "league", league: "FRA", language: "fr")
        let laLiga = Fixtures.feed(scope: "league", league: "ESP", language: "es")
        let serieA = Fixtures.feed(scope: "league", league: "ITA", language: "it")
        // "Nice" and "Lens" are clubs in a Ligue 1 feed, and ordinary words elsewhere.
        #expect(match("Nice et Lens se neutralisent", feed: ligue1).sorted() == ["lens", "nice"])
        #expect(match("Nice finish from the striker through a wide lens", feed: general).isEmpty)
        #expect(match("Nice finish seals it", feed: general).isEmpty)
        // "Como" is a common Spanish word; it is only a club in Italian league feeds.
        #expect(match("Como ya se sabía, el Madrid gana", feed: laLiga) == ["real-madrid"])
        #expect(match("Como batte il Lecce", feed: serieA).sorted() == ["como", "lecce"])
        // Full names still count anywhere.
        #expect(match("OGC Nice appoint new coach", feed: general) == ["nice"])
    }

    @Test func itemsInAClubsOwnFeedAreAlwaysAboutThatClub() {
        let feed = Fixtures.feed(scope: "team", team: "liverpool", league: "ENG")
        #expect(match("Premier League: 10 talking points from the weekend", feed: feed) == ["liverpool"])
        #expect(match("Arsenal go top", feed: feed) == ["liverpool", "arsenal"])
    }

    @Test func followingLiverpoolRealMadridAndInterTagsEachLanguage() {
        let english = Fixtures.feed(scope: "team", team: "liverpool", league: "ENG")
        let spanish = Fixtures.feed(scope: "team", team: "real-madrid", league: "ESP", language: "es")
        let italian = Fixtures.feed(scope: "team", team: "inter", league: "ITA", language: "it")
        #expect(match("Liverpool without two defenders for trip to Porto", feed: english) == ["liverpool"])
        #expect(match("El Real Madrid vence con apuros y sigue líder", feed: spanish) == ["real-madrid"])
        #expect(match("Inter, vittoria di misura: decide un gol nel finale", feed: italian) == ["inter"])
        #expect(match("La Juventus sfida l'Inter a San Siro", feed: italian).sorted() == ["inter", "juventus"])
    }
}

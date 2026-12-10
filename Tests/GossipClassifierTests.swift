import Foundation
import Testing
@testable import Manager0001

@Suite struct GossipClassifierTests {
    private func kind(_ title: String, summary: String = "", language: String = "en", scope: String = "team", followed: Bool = true) -> String {
        GossipClassifier.kind(title: title, summary: summary, language: language, feedScope: scope, matchesFollowedTeam: followed)
    }

    @Test func itemsFromGossipFeedsAreGossip() {
        #expect(kind("Liverpool name squad for Porto", scope: "gossip") == NewsKind.gossip)
    }

    @Test func rumourTermsMakeGossip() {
        #expect(kind("Frimpong linked with Juventus switch") == NewsKind.gossip)
        #expect(kind("Arsenal eye Spanish winger") == NewsKind.gossip)
        #expect(kind("Chelsea submit bid for midfielder") == NewsKind.gossip)
        #expect(kind("Club open talks over new deal") == NewsKind.gossip)
        #expect(kind("Newcastle swoop for striker") == NewsKind.gossip)
        #expect(kind("United are monitoring the situation") == NewsKind.gossip)
        #expect(kind("Forward set to join in January") == NewsKind.gossip)
        #expect(kind("Villa could sign defender on loan") == NewsKind.gossip)
        #expect(kind("Leeds make approach for winger") == NewsKind.gossip)
        #expect(kind("Match report", summary: "Spurs retain an interest in the goalkeeper.") == NewsKind.gossip)
        #expect(kind("Thursday's gossip: Reds want defender") == NewsKind.gossip)
    }

    @Test func termsMatchWholeWordsOnly() {
        // "bid" inside "forbidden" and "eye" inside "eyebrows" are not rumour terms.
        #expect(kind("Forbidden chants raise eyebrows at Anfield") == NewsKind.news)
        #expect(kind("Liverpool beaten 2-0 at home by Chelsea") == NewsKind.news)
    }

    @Test func otherLanguagesHaveTheirOwnTerms() {
        #expect(kind("El Madrid negocia la renovación de su centrocampista", language: "es") == NewsKind.gossip)
        #expect(kind("El fichaje que quiere el Barça", language: "es") == NewsKind.gossip)
        #expect(kind("Calciomercato Inter: offerta pronta per l'esterno", language: "it") == NewsKind.gossip)
        #expect(kind("Bayern: Gerüchte um Wechsel im Winter", language: "de") == NewsKind.gossip)
        #expect(kind("Mercato: le PSG suit une nouvelle piste", language: "fr") == NewsKind.gossip)
        #expect(kind("Inter, vittoria di misura a San Siro", language: "it") == NewsKind.news)
        // English terms are not applied to Spanish text.
        #expect(kind("El Madrid vence y sigue líder", language: "es") == NewsKind.news)
    }

    @Test func leagueFeedItemsWithNoFollowedClubAreLeagueNews() {
        #expect(kind("Premier League confirms festive fixture changes", scope: "league", followed: false) == NewsKind.league)
        #expect(kind("Liverpool beaten at home", scope: "league", followed: true) == NewsKind.news)
        #expect(kind("Clubs to vote on new spending rules", scope: "team", followed: false) == NewsKind.news)
        // A rumour is a rumour wherever it appears.
        #expect(kind("League leaders linked with new striker", scope: "league", followed: false) == NewsKind.gossip)
    }
}

import Foundation
import Testing
@testable import Manager0001

/// Headlines about a club's basketball, handball or futsal side are left out of the news.
@Suite struct OtherSportFilterTests {
    @Test func basketballHeadlinesAreSpottedInEveryLanguage() {
        // Seen in the Real Madrid inbox on 2026-12-10.
        #expect(OtherSportFilter.isOtherSport(title: "Estadísticas del París Basketball - Real Madrid de la jornada 16 de la Euroliga", language: "es"))
        #expect(OtherSportFilter.isOtherSport(title: "París Basketball - Real Madrid en directo | Jornada 16 de la Euroliga", language: "es"))
        #expect(OtherSportFilter.isOtherSport(title: "El Real Madrid de baloncesto gana en el Palau", language: "es"))
        #expect(OtherSportFilter.isOtherSport(title: "Bayern-Basketballer verlieren in der EuroLeague", language: "de"))
        #expect(OtherSportFilter.isOtherSport(title: "Basket: Monaco s'impose à Belgrade", language: "fr"))
        #expect(OtherSportFilter.isOtherSport(title: "Olimpia Milano, la pallacanestro che vince", language: "it"))
        #expect(OtherSportFilter.isOtherSport(title: "Real Madrid sign NBA guard for the EuroLeague run-in", language: "en"))
    }

    @Test func otherIndoorSportsAreSpottedToo() {
        #expect(OtherSportFilter.isOtherSport(title: "El Barça de balonmano conquista la Copa Asobal", language: "es"))
        #expect(OtherSportFilter.isOtherSport(title: "PSG Handball : victoire à Nantes", language: "fr"))
        #expect(OtherSportFilter.isOtherSport(title: "El Barça de fútbol sala cae en la final", language: "es"))
        #expect(OtherSportFilter.isOtherSport(title: "Barça futsal reach the final four", language: "en"))
    }

    @Test func footballHeadlinesAreKept() {
        #expect(!OtherSportFilter.isOtherSport(title: "Laporta ataca a Mourinho por defender al Real Madrid", language: "es"))
        #expect(!OtherSportFilter.isOtherSport(title: "Frimpong linked with Juventus switch in January", language: "en"))
        #expect(!OtherSportFilter.isOtherSport(title: "Real Madrid Femenino golea al Levante", language: "es"))
        // Football's own words in English: a handball is an offence, a volley is a shot.
        #expect(!OtherSportFilter.isOtherSport(title: "VAR awards Liverpool a penalty for handball", language: "en"))
        #expect(!OtherSportFilter.isOtherSport(title: "Salah volley puts Liverpool in the basket of title favourites", language: "en"))
        // Whole words only.
        #expect(!OtherSportFilter.isOtherSport(title: "El Madrid, intratable en la jornada 16", language: "es"))
    }
}

import Foundation
import Testing
@testable import Manager0001

@Suite struct LocalisationTests {
    @Test func theAppNameFollowsTodaysSeason() {
        #expect(AppName.seasonLabel(for: Fixtures.date("2026-12-10T12:00:00Z")) == "26/27")
        #expect(AppName.title(for: Fixtures.date("2026-12-10T12:00:00Z")) == "Manager 26/27")
        // Seasons turn over on 1 July.
        #expect(AppName.seasonLabel(for: Fixtures.date("2027-06-30T12:00:00Z")) == "26/27")
        #expect(AppName.seasonLabel(for: Fixtures.date("2027-07-01T12:00:00Z")) == "27/28")
        #expect(AppName.seasonLabel(for: Fixtures.date("2026-01-15T12:00:00Z")) == "25/26")
        #expect(AppName.seasonLabel(for: Fixtures.date("2099-09-01T12:00:00Z")) == "99/00")
        // The label always agrees with the season used for match data.
        for text in ["2026-08-01T00:00:00Z", "2027-02-14T18:00:00Z", "2030-06-30T23:00:00Z"] {
            let date = Fixtures.date(text)
            let season = SeasonResolver.season(for: date)
            #expect(AppName.seasonLabel(for: date) == "\(season.dropFirst(2).prefix(2))/\(season.suffix(2))")
        }
        #expect(!AppName.title().contains("00/01"))
    }

    /// The bundle for one language's strings, as built from the string catalogue.
    private func bundle(_ code: String) throws -> Bundle {
        let path = try #require(Bundle.main.path(forResource: code, ofType: "lproj"), "No \(code) strings in the app")
        return try #require(Bundle(path: path))
    }

    @Test func spanishItalianGermanAndFrenchAreBuiltIn() throws {
        for code in ["es", "it", "de", "fr"] {
            #expect(Bundle.main.localizations.contains(code))
            let strings = try bundle(code)
            // A spread of labels from the shell, the screens, the data layer and the AI layer.
            let keys = [
                "Fixtures", "Results", "League Tables", "Continue", "Back", "Settings", "News Inbox",
                "Rumours, not confirmed news.", "Loading fixtures", "No open data found",
                "Turn on Apple Intelligence or add your own AI key in Settings to unlock the AI scout.",
                "You can monitor up to 5 clubs. Untick one before adding another."
            ]
            for key in keys {
                let value = strings.localizedString(forKey: key, value: "\u{1}missing", table: nil)
                #expect(value != "\u{1}missing", "\(code) has no translation for \(key)")
                #expect(!value.contains("\u{2014}"))
            }
            // A sentence with values keeps its placeholders.
            let format = strings.localizedString(forKey: "Favourites %lld of %lld", value: "", table: nil)
            #expect(format.components(separatedBy: "lld").count == 3, "\(code): \(format)")
            let filled = String(format: format, locale: Locale(identifier: code), 3, 5)
            #expect(filled.contains("3") && filled.contains("5"))
        }
        // "Fixtures" really is different in each language.
        let words = try ["es", "it", "de", "fr"].map { try bundle($0).localizedString(forKey: "Fixtures", value: "", table: nil) }
        #expect(!words.contains("Fixtures"))
        #expect(!words.contains(""))
    }

    @Test func englishIsTheKeyAndTheFallback() {
        // Tests run in English: every label reads exactly as written in the code.
        #expect(L("Fixtures") == "Fixtures")
        #expect(L("Favourites \(3) of \(5)") == "Favourites 3 of 5")
        #expect(AppLanguage.supported == ["en", "es", "it", "de", "fr"])
        #expect(AppLanguage.supported.contains(AppLanguage.code))
    }

    @Test func roundsAndExtrasAreStoredInEnglishAndShownLocalised() {
        // In English the shown form matches the stored form.
        #expect(MatchRecord.localisedRound("Matchday 15") == "Matchday 15")
        #expect(MatchRecord.localisedRound("League phase MD6") == "League phase MD6")
        #expect(MatchRecord.localisedRound("Quarter-final") == "Quarter-final")
        // Anything unrecognised passes through untouched.
        #expect(MatchRecord.localisedRound("Round 3") == "Round 3")
        #expect(Competition.faCup.displayName == "FA Cup")
        #expect(Competition.league.englishName == "League")
    }
}

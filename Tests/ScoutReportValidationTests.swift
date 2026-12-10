import Foundation
import Testing
@testable import Manager0001

@Suite struct ScoutReportValidationTests {
    private let input: [ScoutInput] = [
        ScoutInput(title: "Frimpong linked with Juventus switch", source: "Sky Sports", link: "https://example.com/1", alsoReportedBy: ["La Gazzetta dello Sport", "Tuttosport"]),
        ScoutInput(title: "Juventus weigh up loan approach", source: "The Guardian", link: "https://example.com/2"),
        ScoutInput(title: "Liverpool eye Bundesliga midfielder", source: "Liverpool Echo", link: "https://example.com/3"),
        ScoutInput(title: "Contract talks with academy forward", source: "The Athletic", link: "https://example.com/4", alsoReportedBy: ["Liverpool Echo"])
    ]

    private func json(_ items: String) -> String { "{\"items\":[\(items)]}" }

    private func item(_ headline: String, _ confidence: String, _ links: [String], blurb: String = "A short blurb.") -> String {
        let list = links.map { "\"\($0)\"" }.joined(separator: ",")
        return "{\"headline\":\"\(headline)\",\"blurb\":\"\(blurb)\",\"confidence\":\"\(confidence)\",\"sourceLinks\":[\(list)]}"
    }

    @Test func keepsItemsThatAreGroundedAndCorrectlyRated() {
        let text = json([
            item("Juventus keen on Frimpong", "Strong", ["https://example.com/1"]),
            item("Midfielder watched", "Thin", ["https://example.com/3"]),
            item("Academy forward to be offered deal", "Mixed", ["https://example.com/4"])
        ].joined(separator: ","))
        let valid = ScoutValidator.validate(json: text, input: input)
        #expect(valid.count == 3)
        #expect(valid[0].headline == "Juventus keen on Frimpong")
        #expect(valid[0].confidenceValue == .strong)
        #expect(valid[0].sourceLinks == ["https://example.com/1"])
        #expect(valid[2].confidenceValue == .mixed)
    }

    @Test func dropsItemsWithLinksThatWereNotSupplied() {
        let text = json([
            item("Invented story", "Thin", ["https://made-up.example/9"]),
            item("Half invented", "Mixed", ["https://example.com/3", "https://made-up.example/9"]),
            item("Midfielder watched", "Thin", ["https://example.com/3"])
        ].joined(separator: ","))
        let valid = ScoutValidator.validate(json: text, input: input)
        #expect(valid.map { $0.headline } == ["Midfielder watched"])
    }

    @Test func dropsItemsWithNoLinks() {
        let text = json([item("No sources at all", "Thin", []), item("Midfielder watched", "Thin", ["https://example.com/3"])].joined(separator: ","))
        #expect(ScoutValidator.validate(json: text, input: input).map { $0.headline } == ["Midfielder watched"])
    }

    @Test func dropsItemsWhoseConfidenceDoesNotMatchTheSourceCount() {
        let text = json([
            item("One source called strong", "Strong", ["https://example.com/3"]),
            item("Three sources called thin", "Thin", ["https://example.com/1"]),
            item("Two sources called strong", "Strong", ["https://example.com/4"]),
            item("Nonsense rating", "Certain", ["https://example.com/3"])
        ].joined(separator: ","))
        #expect(ScoutValidator.validate(json: text, input: input).isEmpty)
    }

    @Test func sourcesAreCountedAcrossAllCitedLinksWithoutDoubleCounting() {
        // Links 2 and 3 have one source each: two independent sources is Mixed.
        // Links 3 and 4 share the Liverpool Echo: Echo and The Athletic is still two.
        // Links 2, 3 and 4 give the Guardian, the Echo and The Athletic: Strong.
        let text = json([
            item("Two single-source stories", "Mixed", ["https://example.com/2", "https://example.com/3"]),
            item("Shared source counted once", "Mixed", ["https://example.com/3", "https://example.com/4"]),
            item("Three between them", "Strong", ["https://example.com/2", "https://example.com/3", "https://example.com/4"]),
            item("Shared source over-rated", "Strong", ["https://example.com/3", "https://example.com/4"])
        ].joined(separator: ","))
        let valid = ScoutValidator.validate(json: text, input: input)
        #expect(valid.map { $0.headline } == ["Two single-source stories", "Shared source counted once", "Three between them"])
    }

    @Test func acceptsABareArrayCodeFencesAndAlternativeKeys() {
        let fenced = "```json\n[\(item("Midfielder watched", "thin", ["https://example.com/3"]))]\n```"
        #expect(ScoutValidator.validate(json: fenced, input: input).count == 1)
        let chatty = "Here is the report:\n\(json(item("Midfielder watched", "Thin", ["https://example.com/3"])))\nHope that helps."
        #expect(ScoutValidator.validate(json: chatty, input: input).count == 1)
        let snake = "{\"items\":[{\"headline\":\"Midfielder watched\",\"blurb\":\"b\",\"confidence\":\"Thin\",\"source_links\":[\"https://example.com/3\"]}]}"
        #expect(ScoutValidator.validate(json: snake, input: input).count == 1)
    }

    @Test func shortRefsStandForTheSuppliedLinks() {
        // The prompt gives each item a ref; the model cites refs and they are turned back into links.
        let prompt = Prompts.digestUser(items: input, summaryLimit: 160)
        #expect(prompt.contains("ref: S1 | Frimpong linked with Juventus switch"))
        #expect(prompt.contains("ref: S4"))
        #expect(!prompt.contains("https://"))
        let text = json([
            item("Juventus keen on Frimpong", "Strong", ["S1"]),
            item("Lower case ref", "Thin", ["s3"]),
            item("A ref that was never supplied", "Thin", ["S9"])
        ].joined(separator: ","))
        let valid = ScoutValidator.validate(json: text, input: input)
        #expect(valid.map { $0.headline } == ["Juventus keen on Frimpong", "Lower case ref"])
        #expect(valid[0].sourceLinks == ["https://example.com/1"])
        #expect(valid[1].sourceLinks == ["https://example.com/3"])
    }

    @Test func rubbishGivesNothing() {
        #expect(ScoutValidator.validate(json: "I could not find anything.", input: input).isEmpty)
        #expect(ScoutValidator.validate(json: "", input: input).isEmpty)
        #expect(ScoutValidator.validate(json: "{\"items\": \"none\"}", input: input).isEmpty)
        let noHeadline = json(item("", "Thin", ["https://example.com/3"]))
        #expect(ScoutValidator.validate(json: noHeadline, input: input).isEmpty)
    }

    @Test func emDashesNeverReachTheScreen() {
        let text = json(item("Midfielder watched \u{2014} again", "Thin", ["https://example.com/3"], blurb: "Scouts went\u{2014}three times."))
        let valid = ScoutValidator.validate(json: text, input: input)
        #expect(valid[0].headline == "Midfielder watched, again")
        #expect(valid[0].blurb == "Scouts went, three times.")
        #expect(!Prompts.scoutSystem(club: "Liverpool", mapping: [:]).contains("\u{2014}"))
    }

    @Test func briefingLinesMayLeaveTheBlurbEmpty() {
        let text = json(item("Liverpool are watching a midfielder.", "Thin", ["https://example.com/3"], blurb: ""))
        #expect(ScoutValidator.validate(json: text, input: input).isEmpty)
        #expect(ScoutValidator.validate(json: text, input: input, requireBlurb: false).count == 1)
    }

    @Test func inputIsLimitedToTheClubTheLast72HoursAndTwelveItems() {
        let now = Fixtures.date("2026-12-10T12:00:00Z")
        var drafts: [NewsDraft] = []
        for index in 0..<20 {
            drafts.append(Fixtures.draft("Story \(index)", link: "https://example.com/n\(index)", source: "BBC Sport", hoursAgo: Double(index + 1), kind: index % 2 == 0 ? NewsKind.news : NewsKind.gossip, now: now))
        }
        drafts.append(Fixtures.draft("Too old", link: "https://example.com/old", source: "BBC Sport", hoursAgo: 80, kind: NewsKind.gossip, now: now))
        drafts.append(Fixtures.draft("Another club", link: "https://example.com/other", source: "BBC Sport", hoursAgo: 1, kind: NewsKind.gossip, teams: ["arsenal"], now: now))
        drafts.append(Fixtures.draft("League ruling", link: "https://example.com/league", source: "BBC Sport", hoursAgo: 1, kind: NewsKind.league, now: now))
        drafts.append(Fixtures.draft("Excluded publisher", link: "https://example.com/excluded", source: "Football Italia", hoursAgo: 1, kind: NewsKind.gossip, now: now))

        let input = ScoutReportService.input(for: "liverpool", items: drafts, now: now, excluded: ["Football Italia"])
        #expect(input.count == 12)
        let links = Set(input.map { $0.link })
        #expect(!links.contains("https://example.com/old"))
        #expect(!links.contains("https://example.com/other"))
        #expect(!links.contains("https://example.com/league"))
        #expect(!links.contains("https://example.com/excluded"))
        // Gossip comes first, newest first.
        #expect(input[0].link == "https://example.com/n1")

        // Summaries are cut to 160 characters in the prompt.
        let long = ScoutInput(title: "T", summary: String(repeating: "x", count: 400), source: "S", link: "https://example.com/long")
        let prompt = Prompts.digestUser(items: [long], summaryLimit: ScoutReportService.summaryLimit)
        #expect(prompt.contains(String(repeating: "x", count: 160)))
        #expect(!prompt.contains(String(repeating: "x", count: 161)))
    }

    @Test func allClubsReportMergesStrongestFirstWithoutRepeats() {
        func scout(_ headline: String, _ confidence: Confidence, _ link: String) -> ScoutItem {
            ScoutItem(headline: headline, blurb: "b", confidence: confidence.rawValue, sourceLinks: [link], teamSlug: nil)
        }
        let liverpool = [scout("L thin", .thin, "l1"), scout("L strong", .strong, "l2"), scout("Shared", .mixed, "s")]
        let madrid = [scout("M mixed", .mixed, "m1"), scout("Shared again", .mixed, "s")]
        let merged = ScoutReportService.merge([liverpool, madrid])
        #expect(merged.map { $0.headline } == ["L strong", "M mixed", "Shared again", "L thin"])
    }

    @Test func confidenceFollowsSourceCount() {
        #expect(Confidence.forSourceCount(1) == .thin)
        #expect(Confidence.forSourceCount(2) == .mixed)
        #expect(Confidence.forSourceCount(3) == .strong)
        #expect(Confidence.forSourceCount(7) == .strong)
    }
}

import Foundation
import SwiftData
import Testing
@testable import Manager0001

/// The whole refresh pipeline with mocked feeds, mocked match files and a mocked AI provider.
@MainActor
@Suite struct RefreshPipelineTests {
    private let now = Fixtures.date("2026-12-10T19:00:00Z")
    /// Widget snapshots are captured here, never written to the real shared container.
    private let snapshots = SnapshotBox()

    final class SnapshotBox {
        var items: [WidgetSnapshot] = []
    }

    private struct World {
        var container: ModelContainer
        var settings: AppSettings
        var http: MockHTTPClient
        var notifier: RecordingNotifier
        var device: MockAIProvider
        var meter: AIUsageMeter
        var engine: AIEngine
        @MainActor var context: ModelContext { container.mainContext }
    }

    private func rfc822(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return formatter.string(from: date)
    }

    private func rss(_ items: [(title: String, link: String, description: String, hoursAgo: Double)]) -> String {
        let body = items.map { item in
            "<item><title>\(item.title)</title><link>\(item.link)</link><description>\(item.description)</description><pubDate>\(rfc822(now.addingTimeInterval(-item.hoursAgo * 3600)))</pubDate></item>"
        }.joined()
        return "<?xml version=\"1.0\"?><rss version=\"2.0\"><channel><title>Feed</title>\(body)</channel></rss>"
    }

    private let englishFile = """
    {"name": "English Premier League 2026/27", "matches": [
      {"round": "Matchday 14", "date": "2026-11-28", "time": "15:00", "team1": "Liverpool FC", "team2": "Leeds United FC", "score": {"ht": [1, 0], "ft": [2, 1]}},
      {"round": "Matchday 15", "date": "2026-12-05", "time": "15:00", "team1": "Liverpool FC", "team2": "Chelsea FC", "score": {"ht": [0, 0], "ft": [0, 2]}},
      {"round": "Matchday 16", "date": "2026-12-13", "time": "16:30", "team1": "Arsenal FC", "team2": "Liverpool FC"},
      {"round": "Matchday 16", "date": "2026-12-12", "time": "15:00", "team1": "Chelsea FC", "team2": "Wimbledon Wanderers"}
    ]}
    """

    private let spanishFile = """
    {"name": "Spain Primera División 2026/27", "matches": [
      {"round": "Matchday 15", "date": "2026-12-06", "time": "21:00", "team1": "Real Madrid CF", "team2": "FC Barcelona", "score": {"ft": [2, 2]}}
    ]}
    """

    private func makeWorld(scoutAnswer: String? = nil, availability: AIAvailabilityState = .available) -> World {
        let container = AppState.makeContainer(inMemory: true)
        let context = container.mainContext
        for info in Fixtures.teams { context.insert(Team(info: info)) }
        try? context.save()

        let settings = AppSettings(defaults: .scratch())
        settings.favourites = ["liverpool", "real-madrid"]
        settings.onboarded = true

        let http = MockHTTPClient()
        http.respond(to: "2026-27/en.1.json", body: englishFile, etag: "\"en-v1\"")
        http.respond(to: "2026-27/es.1.json", body: spanishFile, etag: "\"es-v1\"")
        http.respond(to: "teams/liverpool/rss.xml", body: rss([
            ("Liverpool beaten 2-0 at home by Chelsea", "https://bbc.example/chelsea?at_medium=RSS", "Two second-half goals end the unbeaten home run.", 30),
            ("Frimpong linked with Juventus switch in January", "https://bbc.example/frimpong", "The Italian club are monitoring him.", 5),
            ("An old story from last month", "https://bbc.example/old", "Too old to keep.", 24 * 12)
        ]))
        http.respond(to: "football/liverpool/rss", body: rss([
            ("Frimpong linked with a Juventus switch in January", "https://guardian.example/frimpong", "Juventus are said to be keen.", 3),
            ("Liverpool beaten 2-0 at home by Chelsea", "https://bbc.example/chelsea?at_campaign=rss", "Same article through another feed.", 30)
        ]))
        http.respond(to: "premier-league/rss.xml", body: rss([
            ("Premier League confirms festive fixture changes", "https://bbc.example/fixtures", "Six matches move for television.", 8),
            ("Arsenal go top after late winner", "https://bbc.example/arsenal", "A late goal at Fulham.", 9)
        ]))

        let device = MockAIProvider([.success(scoutAnswer ?? "{\"items\":[]}")])
        let secrets = InMemorySecretStore()
        let meter = AIUsageMeter(defaults: .scratch())
        let aiSettings = AISettings(mode: .auto)
        let engine = AIEngine(
            settings: { aiSettings }, availability: { availability }, secrets: secrets, meter: meter,
            transport: MockAITransport(status: 500, body: "{}"), onDeviceProvider: { device }
        )
        return World(container: container, settings: settings, http: http, notifier: RecordingNotifier(), device: device, meter: meter, engine: engine)
    }

    private func pipeline(_ world: World, engine: Bool = true, at time: Date? = nil) -> RefreshPipeline {
        let clock = time ?? now
        let deps = RefreshDependencies(
            http: world.http,
            engine: engine ? world.engine : nil,
            notifier: world.notifier,
            reloadWidgets: {},
            saveWidgetSnapshot: { [snapshots] in snapshots.items.append($0) },
            now: { clock },
            canRunBackgroundAI: { true },
            catalogue: FeedCatalogue.load()
        )
        return RefreshPipeline(context: world.context, settings: world.settings, deps: deps)
    }

    private func matches(_ world: World) -> [MatchRecord] {
        ((try? world.context.fetch(FetchDescriptor<Match>())) ?? []).map { $0.record }
    }

    private func news(_ world: World) -> [NewsItem] {
        (try? world.context.fetch(FetchDescriptor<NewsItem>())) ?? []
    }

    @Test func aFullRefreshStoresMatchesNewsAndAnEdition() async {
        let world = makeWorld()
        var steps: [String] = []
        let report = await pipeline(world, engine: false).run { step, _ in steps.append(step) }

        // Matches from the open files, current season only.
        let stored = matches(world)
        #expect(stored.count == 5)
        #expect(stored.allSatisfy { $0.season == "2026-27" && $0.source == MatchSource.openFootball })
        let defeat = stored.first { $0.homeSlug == "liverpool" && $0.awaySlug == "chelsea" }
        #expect(defeat?.homeGoals == 0)
        #expect(defeat?.awayGoals == 2)
        #expect(report.matchesStored == 5)

        // A club name that is not in Teams.json is reported for the Sources screen.
        #expect(world.settings.unmatchedNames == ["Wimbledon Wanderers"])
        #expect(report.unmatchedNames == ["Wimbledon Wanderers"])

        // Competitions with no open file are recorded, not silently missing.
        #expect(world.settings.missingCompetitions.contains("UCL"))
        #expect(world.settings.missingCompetitions.contains("FA_CUP"))
        #expect(world.settings.missingCompetitions.contains("EFL_CUP"))
        #expect(world.settings.missingCompetitions.contains("COPA_DEL_REY"))
        // Cups for leagues nobody follows are not looked for.
        #expect(!world.settings.missingCompetitions.contains("DFB_POKAL"))
        #expect(world.http.calls(containing: "de.cup").isEmpty)

        // News: the 12-day-old item is dropped, the same article through two feeds is stored once,
        // and the two near-identical rumour headlines are folded into the earlier one.
        let items = news(world)
        let titles = Set(items.map { $0.title })
        #expect(!titles.contains("An old story from last month"))
        #expect(items.filter { $0.title == "Liverpool beaten 2-0 at home by Chelsea" }.count == 1)
        let rumours = items.filter { $0.title.contains("Frimpong") }
        #expect(rumours.count == 1)
        #expect(rumours.first?.link == "https://bbc.example/frimpong")
        #expect(rumours.first?.source == "BBC Sport")
        #expect(rumours.first?.alsoReportedBy == ["The Guardian"])
        #expect(rumours.first?.kind == NewsKind.gossip)
        #expect(Set(rumours.first?.teamSlugs ?? []) == ["liverpool", "juventus"])

        // Only the feed's own short description is kept, never an article body.
        #expect(items.allSatisfy { $0.summary.count <= 280 })

        let defeatNews = items.first { $0.title.hasPrefix("Liverpool beaten") }
        #expect(defeatNews?.kind == NewsKind.news)
        #expect(defeatNews?.link == "https://bbc.example/chelsea")
        #expect(Set(defeatNews?.teamSlugs ?? []) == ["liverpool", "chelsea"])

        // League feed items about no followed club are league news.
        #expect(items.first { $0.title.hasPrefix("Premier League confirms") }?.kind == NewsKind.league)
        #expect(items.first { $0.title.hasPrefix("Arsenal go top") }?.kind == NewsKind.league)

        // Two stories are about followed clubs: the defeat and the rumour.
        #expect(report.newStories == 2)
        #expect(report.editionLabel == "Evening edition")
        #expect(world.settings.lastEditionDate == now)
        #expect(!report.offline)
        #expect(world.notifier.editions.count == 1)
        #expect(world.notifier.editions.first?.1 == 2)
        #expect(steps.first == "Loading fixtures")
        #expect(steps.contains("Reading the papers"))

        // Feed status is recorded for the Sources screen.
        let feeds = (try? world.context.fetch(FetchDescriptor<Feed>())) ?? []
        let bbc = feeds.first { $0.url.contains("teams/liverpool/rss.xml") }
        #expect(bbc?.lastItemCount == 3)
        #expect(bbc?.lastError == nil)
        #expect(bbc?.lastFetched == now)
        // The Spanish-language search feed exists for Real Madrid even though the mock has no answer for it.
        let spanish = feeds.first { $0.teamSlug == "real-madrid" && $0.url.contains("news.google.com") }
        #expect(spanish?.language == "es")
        #expect(spanish?.lastError != nil)
        // AI did not run without an engine.
        #expect(!report.aiRan)
    }

    @Test func theWidgetSnapshotDescribesThePrimaryClub() async {
        let world = makeWorld()
        world.settings.classicNames = true
        await pipeline(world, engine: false).run()
        let snapshot = snapshots.items.last
        #expect(snapshot?.clubName == "Liverpool")
        #expect(snapshot?.clubCode == "LIV")
        #expect(snapshot?.primaryHex == "C8102E")
        // Position always comes from the current-season table.
        #expect(snapshot?.positionText.hasSuffix("in Premier League") == true)
        #expect(snapshot?.positionText.first?.isNumber == true)
        // Next fixture after "now" is Arsenal away on 13 December.
        #expect(snapshot?.nextMatch?.opponent == "Arsenal")
        #expect(snapshot?.nextMatch?.isHome == false)
        #expect(snapshot?.nextMatch?.competition == "LGE")
        #expect(snapshot?.headline?.title == "Frimpong linked with Juventus switch in January")
        #expect(snapshot?.headline?.isGossip == true)
        // With no AI report the Scout widget falls back to gossip headlines, not labelled as AI.
        #expect(snapshot?.scoutIsAI == false)
        #expect(snapshot?.scoutLines.first?.headline == "Frimpong linked with Juventus switch in January")
        #expect(snapshot?.scoutLines.first?.confidence == nil)
    }

    @Test func matchFilesUseConditionalRequestsOnTheNextRefresh() async {
        let world = makeWorld()
        await pipeline(world, engine: false).run()
        #expect(world.settings.matchFileETags.values.contains("\"en-v1\""))
        #expect(world.http.calls(containing: "en.1.json").last?.etag == nil)

        await pipeline(world, engine: false, at: now.addingTimeInterval(3600)).run()
        #expect(world.http.calls(containing: "en.1.json").last?.etag == "\"en-v1\"")
        // Nothing changed upstream, and nothing was lost here.
        #expect(matches(world).count == 5)
        #expect(world.settings.matchFileStatus["Premier League"] == "Up to date")
    }

    @Test func storiesAboutAClubsOtherSportsAreLeftOutAndCleanedUp() async {
        let world = makeWorld()
        // A basketball story saved before the filter existed.
        world.context.insert(NewsItem(draft: Fixtures.draft("Liverpool basketball side reach EuroLeague final", link: "https://old.example/basket", source: "Test", now: now), fetched: now))
        try? world.context.save()
        world.http.respond(to: "teams/liverpool/rss.xml", body: rss([
            ("Liverpool beaten 2-0 at home by Chelsea", "https://bbc.example/chelsea", "Two second-half goals.", 30),
            ("Liverpool Basketball win EuroLeague opener", "https://bbc.example/basket", "A different sport.", 2)
        ]))
        await pipeline(world, engine: false).run()

        let titles = news(world).map { $0.title }
        #expect(titles.contains("Liverpool beaten 2-0 at home by Chelsea"))
        #expect(!titles.contains { $0.lowercased().contains("basketball") })
    }

    // MARK: Fixture feed first, open files as the fallback

    private func feedRow(round: Int, _ date: String, _ home: String, _ away: String, _ score: (Int, Int)? = nil) -> String {
        let homeScore = score.map { String($0.0) } ?? "null"
        let awayScore = score.map { String($0.1) } ?? "null"
        return "{\"RoundNumber\": \(round), \"DateUtc\": \"\(date)\", \"HomeTeam\": \"\(home)\", \"AwayTeam\": \"\(away)\", \"HomeTeamScore\": \(homeScore), \"AwayTeamScore\": \(awayScore)}"
    }

    /// The same four English matches as the open file, but up to date: the Arsenal game has been played.
    private func englishFeed(arsenalScore: (Int, Int)? = (1, 3)) -> String {
        "[" + [
            feedRow(round: 14, "2026-11-28 15:00:00Z", "Liverpool", "Leeds", (2, 1)),
            feedRow(round: 15, "2026-12-05 15:00:00Z", "Liverpool", "Chelsea", (0, 2)),
            feedRow(round: 16, "2026-12-09 20:00:00Z", "Arsenal", "Liverpool", arsenalScore),
            feedRow(round: 16, "2026-12-12 15:00:00Z", "Chelsea", "Man Utd")
        ].joined(separator: ",") + "]"
    }

    @Test func theFixtureFeedIsUsedBeforeTheOpenFiles() async {
        let world = makeWorld()
        world.http.respond(to: "feed/json/epl-2026", body: englishFeed())
        world.http.respond(to: "feed/json/champions-league-2026", body: "[" + feedRow(round: 6, "2026-12-08 20:00:00Z", "Real Madrid", "Porto", (2, 0)) + "]")
        let report = await pipeline(world, engine: false).run()

        let stored = matches(world)
        let english = stored.filter { $0.leagueCode == "ENG" }
        #expect(english.count == 4)
        #expect(english.allSatisfy { $0.source == MatchSource.fixtureFeed })
        #expect(english.first { $0.homeSlug == "arsenal" }?.awayGoals == 3)
        #expect(english.first { $0.homeSlug == "chelsea" }?.awaySlug == "manchester-united")
        // The open English file was not needed.
        #expect(world.http.calls(containing: "en.1.json").isEmpty)
        #expect(world.settings.matchFileStatus["Premier League"] == "4 matches loaded")

        // Spain is not on the mocked feed, so it falls back to the open file and says so.
        let spanish = stored.filter { $0.leagueCode == "ESP" }
        #expect(spanish.count == 1)
        #expect(spanish.allSatisfy { $0.source == MatchSource.openFootball })
        #expect(world.settings.matchFileStatus["La Liga"] == "1 matches loaded (openfootball)")

        // The Champions League now has data, so it is no longer listed as missing.
        #expect(stored.contains { $0.competition == Competition.championsLeague.rawValue && $0.homeSlug == "real-madrid" })
        #expect(!report.missingCompetitions.contains(Competition.championsLeague.rawValue))
        #expect(report.missingCompetitions.contains(Competition.faCup.rawValue))

        // A live feed with nothing overdue is as of now.
        #expect(world.settings.matchDataAsOf == now)
        #expect(report.unmatchedNames.isEmpty)
    }

    @Test func aFailedFeedFallsBackToTheOpenFilesOnlyWhenNothingFresherIsStored() async {
        let world = makeWorld()
        // First run: the feed is down, so the open file fills in.
        world.http.respond(to: "feed/json/epl-2026", status: 500)
        await pipeline(world, engine: false).run()
        #expect(matches(world).filter { $0.leagueCode == "ENG" }.allSatisfy { $0.source == MatchSource.openFootball })
        #expect(world.settings.matchFileStatus["Premier League"] == "4 matches loaded (openfootball)")

        // Second run: the feed is back and replaces the open file's rows.
        world.http.respond(to: "feed/json/epl-2026", body: englishFeed())
        await pipeline(world, engine: false, at: now.addingTimeInterval(3600)).run()
        #expect(matches(world).filter { $0.leagueCode == "ENG" }.allSatisfy { $0.source == MatchSource.fixtureFeed })

        // Third run: the feed is down again. Its last copy is kept, not swapped for the older open file.
        world.http.respond(to: "feed/json/epl-2026", status: 500)
        let openCalls = world.http.calls(containing: "en.1.json").count
        await pipeline(world, engine: false, at: now.addingTimeInterval(7200)).run()
        let english = matches(world).filter { $0.leagueCode == "ENG" }
        #expect(english.count == 4)
        #expect(english.allSatisfy { $0.source == MatchSource.fixtureFeed })
        #expect(english.first { $0.homeSlug == "arsenal" }?.awayGoals == 3)
        #expect(world.http.calls(containing: "en.1.json").count == openCalls)
        #expect(world.settings.matchFileStatus["Premier League"] == "The server answered 500.")
    }

    @Test func switchingToAFresherSourceDoesNotAnnounceOldResults() async {
        let world = makeWorld()
        // The open file is weeks behind: neither Liverpool match has a score in it.
        let behind = englishFile
            .replacingOccurrences(of: ", \"score\": {\"ht\": [1, 0], \"ft\": [2, 1]}", with: "")
            .replacingOccurrences(of: ", \"score\": {\"ht\": [0, 0], \"ft\": [0, 2]}", with: "")
            .replacingOccurrences(of: "\"date\": \"2026-12-13\", \"time\": \"16:30\"", with: "\"date\": \"2026-12-09\", \"time\": \"20:00\"")
        world.http.respond(to: "2026-27/en.1.json", body: behind, etag: "\"en-v0\"")
        await pipeline(world, engine: false).run()
        #expect(matches(world).filter { $0.leagueCode == "ENG" && $0.isPlayed }.isEmpty)

        // The feed arrives with every score. Only the match from the last few days is news.
        world.http.respond(to: "feed/json/epl-2026", body: englishFeed())
        let report = await pipeline(world, engine: false, at: now.addingTimeInterval(3600)).run()
        #expect(report.results == ["Arsenal 1-3 Liverpool"])
        #expect(world.notifier.results == ["Arsenal 1-3 Liverpool"])
        #expect(matches(world).filter { $0.leagueCode == "ENG" && $0.isPlayed }.count == 3)
    }

    @Test func aNewResultIsReportedAndMatchesFromOtherSeasonsAreDeleted() async {
        let world = makeWorld()
        await pipeline(world, engine: false).run()

        // A leftover row from last season.
        var stale = Fixtures.match("liverpool", 1, 0, "everton")
        stale.season = "2025-26"
        world.context.insert(Match(record: stale))
        try? world.context.save()
        #expect(matches(world).count == 6)

        // The file is updated upstream with the Arsenal result.
        let updated = englishFile.replacingOccurrences(
            of: "\"team1\": \"Arsenal FC\", \"team2\": \"Liverpool FC\"}",
            with: "\"team1\": \"Arsenal FC\", \"team2\": \"Liverpool FC\", \"score\": {\"ft\": [1, 3]}}"
        )
        world.http.respond(to: "2026-27/en.1.json", body: updated, etag: "\"en-v2\"")
        world.settings.classicNames = true
        let report = await pipeline(world, engine: false, at: now.addingTimeInterval(4 * 86_400)).run()

        #expect(report.results == ["Arsenal 1-3 Liverpool"])
        #expect(world.notifier.results == ["Arsenal 1-3 Liverpool"])
        let stored = matches(world)
        #expect(stored.count == 5)
        #expect(stored.allSatisfy { $0.season == "2026-27" })
        #expect(stored.first { $0.homeSlug == "arsenal" }?.awayGoals == 3)
    }

    @Test func theScoutReportRunsOnDeviceAndIsGrounded() async {
        // One grounded item, one citing a link that was never supplied, one with the wrong rating.
        let answer = """
        {"items":[
          {"headline":"Juventus keen on Frimpong","blurb":"Two outlets say the Italian club are monitoring the full-back.","confidence":"Mixed","sourceLinks":["S1"]},
          {"headline":"Invented bid","blurb":"Made up.","confidence":"Thin","sourceLinks":["https://made-up.example/1"]},
          {"headline":"Over-rated","blurb":"One source only.","confidence":"Strong","sourceLinks":["https://bbc.example/chelsea"]}
        ]}
        """
        let world = makeWorld(scoutAnswer: answer)
        let report = await pipeline(world).run(trigger: .askScout)
        #expect(report.aiRan)

        let digests = (try? world.context.fetch(FetchDescriptor<AIDigest>())) ?? []
        let liverpool = digests.first { $0.kind == DigestKind.scout && $0.teamSlug == "liverpool" }
        #expect(liverpool?.provider == "on-device")
        #expect(liverpool?.items.map { $0.headline } == ["Juventus keen on Frimpong"])
        #expect(liverpool?.items.first?.sourceLinks == ["https://bbc.example/frimpong"])
        #expect(liverpool?.items.first?.teamSlug == "liverpool")

        // "All clubs" is the per-club reports merged.
        let all = digests.first { $0.kind == DigestKind.scout && $0.teamSlug == nil }
        #expect(all?.items.map { $0.headline } == ["Juventus keen on Frimpong"])

        // On-device runs are never counted against the cloud cap.
        #expect(world.meter.requestsThisMonth == 0)
        // Only headlines, short summaries, sources and links were sent.
        #expect(world.device.lastUser.contains("ref: S1"))
        #expect(!world.device.lastUser.contains("https://"))
        #expect(world.device.calls >= 1)
    }

    @Test func pullToRefreshOnlyRunsTheScoutWhenTheLastReportIsOverThreeHoursOld() async {
        let world = makeWorld(scoutAnswer: "{\"items\":[]}")
        let first = await pipeline(world).run(trigger: .manual)
        #expect(first.aiRan)
        let callsAfterFirst = world.device.calls

        let soon = await pipeline(world, at: now.addingTimeInterval(3600)).run(trigger: .manual)
        #expect(!soon.aiRan)
        #expect(world.device.calls == callsAfterFirst)

        let later = await pipeline(world, at: now.addingTimeInterval(4 * 3600)).run(trigger: .manual)
        #expect(later.aiRan)

        // "Ask the scout" always runs.
        let asked = await pipeline(world, at: now.addingTimeInterval(4 * 3600 + 60)).run(trigger: .askScout)
        #expect(asked.aiRan)
    }

    @Test func withoutAModelOrKeyEverythingElseStillWorks() async {
        let world = makeWorld(availability: .deviceNotEligible)
        let report = await pipeline(world).run(trigger: .askScout)
        #expect(!report.aiRan)
        #expect(world.device.calls == 0)
        #expect(report.matchesStored == 5)
        #expect(report.newStories == 2)
        #expect(((try? world.context.fetch(FetchDescriptor<AIDigest>())) ?? []).isEmpty)
    }

    @Test func offlineKeepsTheLastEdition() async {
        let world = makeWorld()
        await pipeline(world, engine: false).run()
        let stories = news(world).count
        let edition = world.settings.lastEditionDate

        world.http.failEverythingOffline = true
        let report = await pipeline(world, engine: false, at: now.addingTimeInterval(7200)).run()
        #expect(report.offline)
        #expect(world.settings.isOffline)
        // Cached items stay and the edition time does not move.
        #expect(news(world).count == stories)
        #expect(matches(world).count == 5)
        #expect(world.settings.lastEditionDate == edition)
        #expect(world.notifier.editions.count == 1)

        world.http.failEverythingOffline = false
        let back = await pipeline(world, engine: false, at: now.addingTimeInterval(10_800)).run()
        #expect(!back.offline)
        #expect(!world.settings.isOffline)
    }

    @Test func aClubCalendarFillsCompetitionsWithNoOpenData() async {
        let world = makeWorld()
        let liverpool = ((try? world.context.fetch(FetchDescriptor<Team>())) ?? []).first { $0.slug == "liverpool" }
        liverpool?.calendarURL = "webcal://calendar.example/liverpool.ics"
        try? world.context.save()
        world.http.respond(to: "calendar.example/liverpool.ics", body: """
        BEGIN:VCALENDAR
        BEGIN:VEVENT
        DTSTART:20261216T200000Z
        SUMMARY:Porto v Liverpool
        DESCRIPTION:UEFA Champions League
        END:VEVENT
        BEGIN:VEVENT
        DTSTART:20261213T140000Z
        SUMMARY:Arsenal v Liverpool
        DESCRIPTION:Premier League
        END:VEVENT
        END:VCALENDAR
        """)
        await pipeline(world, engine: false).run()
        let stored = matches(world)
        // The Champions League fixture comes from the calendar.
        let porto = stored.first { $0.homeSlug == "porto" }
        #expect(porto?.competition == "UCL")
        #expect(porto?.source == MatchSource.clubCalendar)
        // The league match is the open file's row, with the calendar's kick-off time (the TV move).
        let arsenal = stored.filter { $0.homeSlug == "arsenal" && $0.awaySlug == "liverpool" }
        #expect(arsenal.count == 1)
        #expect(arsenal.first?.source == MatchSource.openFootball)
        #expect(arsenal.first?.date == Fixtures.date("2026-12-13T14:00:00Z"))
        #expect(stored.count == 6)
        #expect(world.settings.calendarStatus["liverpool"] == "2 fixtures loaded")
    }

    @Test func aUserAddedFeedIsFetchedAndTagged() async {
        let world = makeWorld()
        let feed = Feed(url: "https://myfeed.example/rss", name: "My Liverpool blog", scope: "team", teamSlug: "liverpool", leagueCode: "ENG", language: "en", isEnabled: true, isUserAdded: true, publisher: "My Liverpool blog")
        world.context.insert(feed)
        try? world.context.save()
        world.http.respond(to: "myfeed.example/rss", body: rss([("Reds prepare for Porto", "https://myfeed.example/porto", "Training notes.", 2)]))
        await pipeline(world, engine: false).run()
        let item = news(world).first { $0.link == "https://myfeed.example/porto" }
        #expect(item?.source == "My Liverpool blog")
        #expect(item?.teamSlugs == ["liverpool"])
        // The user's feed survives the catalogue sync.
        let feeds = (try? world.context.fetch(FetchDescriptor<Feed>())) ?? []
        #expect(feeds.contains { $0.url == "https://myfeed.example/rss" && $0.isUserAdded && $0.lastItemCount == 1 })
        // A feed that is switched off is not fetched at all.
        let off = Feed(url: "https://off.example/rss", name: "Off", scope: "team", teamSlug: "liverpool", isEnabled: false, isUserAdded: true)
        world.context.insert(off)
        try? world.context.save()
        await pipeline(world, engine: false, at: now.addingTimeInterval(3600)).run()
        #expect(world.http.calls(containing: "off.example").isEmpty)
    }

    @Test func googleNewsIsCappedAtFiftyItemsPerClub() async {
        let world = makeWorld()
        #expect(FeedCatalogue.load().searchItemCapPerClub == 50)
        // The club's two search feeds (news and gossip) return 80 different stories each.
        var stories: [(title: String, link: String, description: String, hoursAgo: Double)] = []
        for index in 0..<80 {
            stories.append(("Liverpool a\(index) b\(index) c\(index) - Paper \(index)", "https://news.google.com/rss/articles/n\(index)", "", Double(index) / 2))
        }
        world.http.respond(to: "news.google.com/rss/search?q=%22Liverpool", body: rss(stories))
        let report = await pipeline(world, engine: false).run()
        let stored = news(world)
        let search = stored.filter { NewsCap.isSearchItem($0.link) && $0.teamSlugs.contains("liverpool") }
        #expect(search.count == 50)
        // The newest fifty are the ones kept.
        #expect(search.contains { $0.link == "https://news.google.com/rss/articles/n0" })
        #expect(search.contains { $0.link == "https://news.google.com/rss/articles/n49" })
        #expect(!search.contains { $0.link == "https://news.google.com/rss/articles/n50" })
        // The publishers' own feeds are untouched, and only stored stories count as new.
        #expect(stored.contains { $0.link == "https://bbc.example/frimpong" })
        #expect(report.newStories == 52)

        // The cap still holds after a second refresh brings newer stories.
        var newer: [(title: String, link: String, description: String, hoursAgo: Double)] = []
        for index in 0..<20 {
            newer.append(("Liverpool x\(index) y\(index) z\(index) - Paper \(index)", "https://news.google.com/rss/articles/m\(index)", "", Double(index) / 4))
        }
        world.http.respond(to: "news.google.com/rss/search?q=%22Liverpool", body: rss(newer))
        await pipeline(world, engine: false, at: now.addingTimeInterval(3600)).run()
        let after = news(world).filter { NewsCap.isSearchItem($0.link) && $0.teamSlugs.contains("liverpool") }
        #expect(after.count == 50)
        #expect(after.filter { $0.link.contains("/m") }.count == 20)
    }

    @Test func sampleDataLoadsThreeLeaguesSixClubsAndAboutThirtyStories() throws {
        let sample = try #require(SampleData.load())
        #expect(sample.leagues == ["ENG", "ESP", "ITA"])
        #expect(sample.teams.count == 6)
        #expect(sample.teams.contains("liverpool"))
        #expect(sample.news.count >= 30)
        let records = sample.matchRecords(now: now, directory: Fixtures.directory)
        #expect(records.contains { $0.isPlayed } && records.contains { !$0.isPlayed })
        #expect(Set(records.compactMap { $0.leagueCode }) == ["ENG", "ESP", "ITA"])
        #expect(records.contains { $0.competition == "UCL" && $0.homeSlug == "porto" && !$0.isPlayed })
        #expect(records.contains { $0.penalties == "6-5" })
        #expect(records.contains { $0.leg == 2 && $0.aggregate == "3-2" })
        let tables = LeagueTables.compute(matches: records, adjustments: [], season: SeasonResolver.season(for: now))
        #expect(tables["ENG"]?.count == 20)
        #expect(tables["UCL"]?.contains { $0.teamSlug == "liverpool" } == true)
    }
}

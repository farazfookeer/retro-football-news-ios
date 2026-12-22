import Foundation
import SwiftData

/// What a refresh did, for the UI, notifications and tests.
struct RefreshReport: Equatable {
    var editionLabel: String = ""
    var newStories: Int = 0
    var storedStories: Int = 0
    var matchesStored: Int = 0
    var feedsFetched: Int = 0
    var feedsFailed: Int = 0
    var offline: Bool = false
    var missingCompetitions: [String] = []
    var unmatchedNames: [String] = []
    var results: [String] = []
    var scoutReports: Int = 0
    var aiRan: Bool = false
}

struct RefreshDependencies {
    var http: HTTPClient
    var engine: AIEngine?
    var notifier: Notifying = SilentNotifier()
    var reloadWidgets: () -> Void = {}
    /// Where the widget snapshot goes: the shared app group file in the app, a capture in tests.
    var saveWidgetSnapshot: (WidgetSnapshot) -> Void = { $0.save() }
    var now: () -> Date = Date.init
    /// Background AI runs only when charging or above 30% battery.
    var canRunBackgroundAI: () -> Bool = { true }
    var catalogue: FeedCatalogue = .load()
    /// The fixture feed tried first for leagues and the Champions League; `.none` switches it off.
    var fixtureFeed: FixtureFeedConfig = .load()
}

enum RefreshTrigger {
    case manual // Continue long-press or pull-to-refresh
    case askScout // the "Ask the scout" button
    case background
}

/// The whole refresh as one async function, testable with mocks:
/// fixture feed (open match files as fallback) and club calendars -> parse -> match club names -> save matches -> (tables are
/// computed from the saved matches) -> fetch enabled feeds -> parse -> classify -> match teams ->
/// de-duplicate -> save -> AI Scout Reports -> widget reload -> "edition ready" notification.
@MainActor
final class RefreshPipeline {
    static let keepWindow: TimeInterval = 7 * 86_400
    static let deleteAfter: TimeInterval = 30 * 86_400
    static let aiMinimumGap: TimeInterval = 3 * 3600
    /// A result is announced only if the match kicked off within this long ago.
    static let resultNewsWindow: TimeInterval = 4 * 86_400

    /// True when the feed looks out of date: several matches from the last ten days that should have
    /// finished (kick-off more than a day ago) still have no score. A few postponed matches do not
    /// trip it. On 2026-12-22 the feed was seen a day and a half behind after a full weekend.
    nonisolated static func feedIsBehind(_ records: [MatchRecord], now: Date) -> Bool {
        let from = now.addingTimeInterval(-10 * 86_400)
        let to = now.addingTimeInterval(-86_400)
        return records.filter { !$0.isPlayed && $0.date > from && $0.date < to }.count >= 5
    }

    let context: ModelContext
    let settings: AppSettings
    let deps: RefreshDependencies

    init(context: ModelContext, settings: AppSettings, deps: RefreshDependencies) {
        self.context = context
        self.settings = settings
        self.deps = deps
    }

    @discardableResult
    func run(trigger: RefreshTrigger = .manual, progress: (String, Double) -> Void = { _, _ in }) async -> RefreshReport {
        var report = RefreshReport()
        let now = deps.now()
        let season = SeasonResolver.season(for: now)
        let teams = ((try? context.fetch(FetchDescriptor<Team>())) ?? [])
        let infos = teams.map { $0.info }
        let followed = settings.favourites.compactMap { slug in infos.first { $0.slug == slug } }
        let followedSlugs = Set(followed.map { $0.slug })
        let directory = TeamDirectory(teams: infos)
        var offlineFailures = 0
        var networkAttempts = 0

        // 1. Fixtures, results and the data behind the tables.
        progress(L("Loading fixtures"), 0.05)
        let matchOutcome = await refreshMatches(season: season, infos: infos, followed: followed, directory: directory, now: now)
        report.matchesStored = matchOutcome.stored
        report.missingCompetitions = matchOutcome.missing
        report.unmatchedNames = matchOutcome.unmatched
        report.results = matchOutcome.results
        offlineFailures += matchOutcome.offlineFailures
        networkAttempts += matchOutcome.attempts

        // 2. News and gossip.
        progress(L("Reading the papers"), 0.4)
        deps.catalogue.sync(context: context, followed: followed)
        let newsOutcome = await refreshNews(infos: infos, followedSlugs: followedSlugs, now: now)
        report.newStories = newsOutcome.newStories
        report.storedStories = newsOutcome.stored
        report.feedsFetched = newsOutcome.fetched
        report.feedsFailed = newsOutcome.failed
        offlineFailures += newsOutcome.offlineFailures
        networkAttempts += newsOutcome.attempts

        report.offline = networkAttempts > 0 && offlineFailures == networkAttempts
        settings.isOffline = report.offline

        // 3. AI Scout Reports, if AI is available.
        let names = NameResolver(teams: infos, classic: settings.classicNames)
        if let engine = deps.engine, engine.isAvailable, !followed.isEmpty, !report.offline {
            let lastDigest = ((try? context.fetch(FetchDescriptor<AIDigest>())) ?? []).map { $0.created }.max()
            let stale = lastDigest.map { now.timeIntervalSince($0) > Self.aiMinimumGap } ?? true
            let allowed: Bool
            switch trigger {
            case .askScout: allowed = true
            case .manual: allowed = stale
            case .background: allowed = stale && deps.canRunBackgroundAI()
            }
            if allowed {
                progress(L("Scout writing report"), 0.75)
                report.scoutReports = await runScout(engine: engine, followed: followed, names: names, now: now)
                report.aiRan = true
            }
        }

        // 4. Edition, widgets and notifications.
        progress(L("Printing the edition"), 0.95)
        try? context.save()
        if !report.offline {
            report.editionLabel = Wording.editionLabel(for: now)
            settings.lastEditionDate = now
            settings.lastEditionLabel = report.editionLabel
            if settings.sampleMode, report.matchesStored > 0 { settings.sampleMode = false }
        } else {
            report.editionLabel = settings.lastEditionLabel
        }
        writeWidgetSnapshot(infos: infos, names: names, season: season, now: now)
        deps.reloadWidgets()
        if !report.offline {
            deps.notifier.editionReady(label: report.editionLabel, newStories: report.newStories)
            for line in report.results { deps.notifier.resultIn(line) }
            scheduleMatchdayReminders(followedSlugs: followedSlugs, names: names, now: now)
        }
        progress(L("Done"), 1)
        return report
    }

    // MARK: Matches

    private struct MatchOutcome {
        var stored = 0
        var missing: [String] = []
        var unmatched: [String] = []
        var results: [String] = []
        var offlineFailures = 0
        var attempts = 0
    }

    private func refreshMatches(season: String, infos: [TeamInfo], followed: [TeamInfo], directory: TeamDirectory, now: Date) async -> MatchOutcome {
        var outcome = MatchOutcome()
        let source = MatchFileSource(http: deps.http)
        let feed = FixtureFeedSource(http: deps.http, config: deps.fixtureFeed)
        let feedNames = FixtureFeedNames(teams: infos, overrides: deps.fixtureFeed.names)
        let existingRows = (try? context.fetch(FetchDescriptor<Match>())) ?? []

        // Current season only: anything from another season goes.
        for row in existingRows where row.season != season {
            context.delete(row)
        }
        let currentRows = existingRows.filter { $0.season == season }
        let previous = Dictionary(currentRows.map { ($0.key, $0.record) }, uniquingKeysWith: { a, _ in a })
        var openRecords = currentRows.filter { MatchSource.wholeCompetition.contains($0.source) }.map { $0.record }
        var calendarRecords = currentRows.filter { $0.source == MatchSource.clubCalendar }.map { $0.record }
        let hadSample = currentRows.contains { $0.source == MatchSource.sample }
        var gotRealData = false

        // All five leagues are loaded so every table and the club picker can show today's positions.
        // The Champions League and the cups are only looked for when a followed club could be in them.
        // Each competition is tried on the fixture feed first; the open match files are the fallback.
        let followedLeagues = Set(followed.map { $0.leagueCode })
        var targets = LeagueInfo.all.map { MatchFileSource.leagueTarget($0, season: season) }
        targets += MatchFileSource.targets(leagueCodes: followedLeagues, season: season).filter { $0.competition != .league }

        var etags = settings.matchFileETags
        var status = settings.matchFileStatus
        var missing: [String] = []
        var unmatched: [String] = []
        var feedLoaded = false

        await withTaskGroup(of: (MatchFileTarget, MatchFileOutcome, Bool).self) { group in
            for target in targets {
                let stored = openRecords.filter { $0.competition == target.competition.rawValue && $0.leagueCode == target.leagueCode }
                let hasFeedRows = stored.contains { $0.source == MatchSource.fixtureFeed }
                // With no stored open-file rows for a target the ETag is ignored, so a wiped database refills.
                let useETags = stored.contains { $0.source == MatchSource.openFootball } ? etags : [:]
                group.addTask {
                    if feed.url(for: target, season: season) != nil {
                        let fresh = await feed.load(target, season: season, names: feedNames)
                        if case .parsed = fresh { return (target, fresh, true) }
                        // The feed's last good copy is newer than the open files, so it is kept
                        // rather than replaced by the fallback.
                        if hasFeedRows {
                            if case .missing = fresh { return (target, .failed(L("The match file could not be reached.")), true) }
                            return (target, fresh, true)
                        }
                    }
                    return (target, await source.load(target, season: season, etags: useETags, directory: directory), false)
                }
            }
            for await (target, result, fromFeed) in group {
                outcome.attempts += 1
                switch result {
                case .notModified:
                    status[target.label] = L("Up to date")
                case .parsed(let parsed, let etag, let url):
                    gotRealData = true
                    feedLoaded = feedLoaded || fromFeed
                    openRecords.removeAll { $0.competition == target.competition.rawValue && $0.leagueCode == target.leagueCode }
                    openRecords += parsed.matches
                    if let etag { etags[url.absoluteString] = etag }
                    unmatched += parsed.unmatchedNames
                    let loaded = L("\(parsed.matches.count) matches loaded")
                    status[target.label] = fromFeed ? loaded : "\(loaded) (openfootball)"
                case .missing:
                    missing.append(target.competition.rawValue)
                    status[target.label] = L("No open data found")
                case .failed(let message):
                    if message == FeedFetcher.offlineMessage { outcome.offlineFailures += 1 }
                    status[target.label] = message
                }
            }
        }

        // Official club calendars: the fallback for competitions without an open file.
        var calendarStatus: [String: String] = [:]
        let withCalendars = followed.compactMap { team -> (TeamInfo, URL)? in
            guard let text = team.calendarURL, let url = ClubCalendarSource.url(from: text) else { return nil }
            return (team, url)
        }
        // Calendar rows for clubs that are no longer followed (or lost their calendar) are dropped.
        let calendarOwners = Set(withCalendars.map { $0.0.slug })
        calendarRecords.removeAll { record in !calendarOwners.contains(record.homeSlug) && !calendarOwners.contains(record.awaySlug) }
        for (team, url) in withCalendars {
            outcome.attempts += 1
            do {
                let response = try await deps.http.get(url, etag: nil, lastModified: nil, timeout: 15)
                guard (200..<300).contains(response.status), let text = String(data: response.data, encoding: .utf8) else {
                    calendarStatus[team.slug] = L("The calendar could not be loaded (\(response.status)).")
                    continue
                }
                let records = ClubCalendarSource.records(icsText: text, owner: team, season: season, directory: directory)
                calendarRecords.removeAll { $0.involves(team.slug) }
                calendarRecords += records
                calendarStatus[team.slug] = records.count == 1 ? L("1 fixture loaded") : L("\(records.count) fixtures loaded")
                gotRealData = gotRealData || !records.isEmpty
            } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
                outcome.offlineFailures += 1
                calendarStatus[team.slug] = FeedFetcher.offlineMessage
            } catch {
                calendarStatus[team.slug] = L("The calendar could not be reached.")
            }
        }

        // Merge and save.
        var merged = MatchMerger.merge(open: openRecords, calendar: MatchMerger.dedupeCalendar(calendarRecords))
        if hadSample, !gotRealData {
            merged += currentRows.filter { $0.source == MatchSource.sample }.map { $0.record }
        }
        var rowsByKey = Dictionary(currentRows.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        var wantedKeys: Set<String> = []
        for record in merged {
            let key = record.key
            guard wantedKeys.insert(key).inserted else { continue }
            if let row = rowsByKey[key] {
                if row.record != record { row.apply(record) }
            } else {
                let row = Match(record: record)
                context.insert(row)
                rowsByKey[key] = row
            }
        }
        for row in currentRows where !wantedKeys.contains(row.key) {
            context.delete(row)
        }
        try? context.save()
        outcome.stored = wantedKeys.count

        // "Result in" lines: followed clubs' matches that have a score now and did not before.
        if !previous.isEmpty {
            let names = NameResolver(teams: infos, classic: settings.classicNames)
            let followedSlugs = Set(followed.map { $0.slug })
            var previousByPair: [String: MatchRecord] = [:]
            for record in previous.values {
                previousByPair["\(record.competition)|\(record.round)|\(record.homeSlug)|\(record.awaySlug)"] = record
            }
            // Only recent matches count as news: a source catching up on old results stays quiet.
            let recent = now.addingTimeInterval(-Self.resultNewsWindow)
            for record in merged where record.isPlayed && record.date > recent && (followedSlugs.contains(record.homeSlug) || followedSlugs.contains(record.awaySlug)) {
                let pair = "\(record.competition)|\(record.round)|\(record.homeSlug)|\(record.awaySlug)"
                guard let before = previousByPair[pair], !before.isPlayed, let h = record.homeGoals, let a = record.awayGoals else { continue }
                outcome.results.append("\(names.name(record.homeSlug, fallback: record.homeName)) \(h)-\(a) \(names.name(record.awaySlug, fallback: record.awayName))")
            }
        }

        // Freshness. The fixture feed is live, so its data is as of now unless it is visibly behind;
        // then, as for the open files without a known change date, it is as of the newest result.
        if feedLoaded {
            let feedRecords = merged.filter { $0.source == MatchSource.fixtureFeed }
            let newest = feedRecords.filter { $0.isPlayed }.map { $0.date }.max()
            settings.matchDataAsOf = Self.feedIsBehind(feedRecords, now: now) ? (newest ?? now) : now
        } else if gotRealData || settings.matchDataAsOf == nil {
            if let updated = await source.lastUpdate(season: season) {
                settings.matchDataAsOf = updated
            } else if let newest = merged.filter({ $0.isPlayed && $0.source == MatchSource.openFootball }).map({ $0.date }).max() {
                settings.matchDataAsOf = newest
            }
        }

        outcome.missing = Competition.allCases.map { $0.rawValue }.filter { missing.contains($0) }
        outcome.unmatched = Array(Set(unmatched)).sorted()
        if outcome.attempts > outcome.offlineFailures {
            settings.missingCompetitions = outcome.missing
            settings.unmatchedNames = outcome.unmatched
        }
        settings.matchFileETags = etags
        settings.matchFileStatus = status
        settings.calendarStatus = calendarStatus
        return outcome
    }

    // MARK: News

    private struct NewsOutcome {
        var newStories = 0
        var stored = 0
        var fetched = 0
        var failed = 0
        var offlineFailures = 0
        var attempts = 0
    }

    private func refreshNews(infos: [TeamInfo], followedSlugs: Set<String>, now: Date) async -> NewsOutcome {
        var outcome = NewsOutcome()
        let feeds = ((try? context.fetch(FetchDescriptor<Feed>())) ?? []).filter { $0.isEnabled }
        let fetcher = FeedFetcher(http: deps.http)
        let matcher = TeamMatcher(teams: infos)
        let leagueOf = Dictionary(infos.map { ($0.slug, $0.leagueCode) }, uniquingKeysWith: { a, _ in a })
        var fresh: [NewsDraft] = []

        struct Job: Sendable {
            var url: String
            var etag: String?
            var lastModified: String?
        }
        let jobs = feeds.map { Job(url: $0.url, etag: $0.etag, lastModified: $0.lastModified) }
        var outcomes: [String: FeedFetchOutcome] = [:]
        // Each feed is fetched at most once per refresh, a few at a time.
        var index = 0
        while index < jobs.count {
            let batch = Array(jobs[index..<min(index + 6, jobs.count)])
            index += batch.count
            await withTaskGroup(of: (String, FeedFetchOutcome).self) { group in
                for job in batch {
                    group.addTask { (job.url, await fetcher.fetch(url: job.url, etag: job.etag, lastModified: job.lastModified)) }
                }
                for await (url, result) in group { outcomes[url] = result }
            }
        }

        for feed in feeds {
            guard let result = outcomes[feed.url] else { continue }
            outcome.attempts += 1
            let ref = feed.snapshot
            switch result {
            case .notModified:
                feed.lastFetched = now
                feed.lastError = nil
                outcome.fetched += 1
            case .failed(let message):
                feed.lastFetched = now
                feed.lastError = message
                outcome.failed += 1
                if message == FeedFetcher.offlineMessage { outcome.offlineFailures += 1 }
            case .items(let items, let etag, let lastModified):
                feed.lastFetched = now
                feed.lastError = nil
                feed.lastItemCount = items.count
                feed.etag = etag
                feed.lastModified = lastModified
                outcome.fetched += 1
                let isAggregator = feed.url.contains("news.google.com")
                for item in items {
                    let published = min(item.published ?? now, now)
                    // Only keep items from the last 7 days.
                    guard now.timeIntervalSince(published) <= Self.keepWindow else { continue }
                    var title = item.title
                    var source = feed.publisher
                    var summary = item.summary
                    if isAggregator {
                        // Aggregator titles end " - Publisher" and the description is only a list of links.
                        if let name = item.sourceName {
                            source = name
                            if title.hasSuffix(" - \(name)") { title = String(title.dropLast(name.count + 3)) }
                        }
                        summary = ""
                    }
                    let slugs = matcher.match(title: title, summary: summary, feed: ref)
                    let kind = GossipClassifier.kind(
                        title: title, summary: summary, language: feed.language, feedScope: feed.scope,
                        matchesFollowedTeam: slugs.contains(where: followedSlugs.contains)
                    )
                    fresh.append(
                        NewsDraft(
                            link: item.link, title: title, summary: summary, source: source, published: published,
                            language: feed.language, kind: kind, teamSlugs: slugs,
                            leagueCode: feed.leagueCode ?? slugs.first.flatMap { leagueOf[$0] }
                        )
                    )
                }
            }
        }

        // De-duplicate against what is already stored, then save.
        let rows = (try? context.fetch(FetchDescriptor<NewsItem>())) ?? []
        var rowsByLink = Dictionary(rows.map { ($0.link, $0) }, uniquingKeysWith: { a, _ in a })
        for row in rows where now.timeIntervalSince(row.published) > Self.deleteAfter {
            context.delete(row)
            rowsByLink[row.link] = nil
        }
        let existing = rowsByLink.values.map { $0.draft }
        // Stories about a club's basketball, handball or futsal side are left out, new or stored.
        let football = (existing + fresh).filter { !OtherSportFilter.isOtherSport(title: $0.title, language: $0.language) }
        let deduped = Deduper.dedupe(football)
        // Cap the news search items per club so two 100-item search feeds cannot flood the inbox.
        let capped = NewsCap.linksToDrop(
            items: deduped, followed: Array(followedSlugs), cap: deps.catalogue.searchItemCapPerClub ?? NewsCap.defaultCap
        )
        let kept = deduped.filter { !capped.contains($0.link) }
        var keptLinks: Set<String> = []
        for draft in kept {
            keptLinks.insert(draft.link)
            if let row = rowsByLink[draft.link] {
                if row.teamSlugs != draft.teamSlugs { row.teamSlugs = draft.teamSlugs }
                if row.alsoReportedBy != draft.alsoReportedBy { row.alsoReportedBy = draft.alsoReportedBy }
                if row.kind != draft.kind { row.kind = draft.kind }
            } else {
                context.insert(NewsItem(draft: draft, fetched: now))
                if draft.teamSlugs.contains(where: followedSlugs.contains) { outcome.newStories += 1 }
            }
        }
        // A stored item that duplicated an earlier one is folded into it; one pushed past the cap goes.
        for (link, row) in rowsByLink where !keptLinks.contains(link) {
            context.delete(row)
        }
        try? context.save()
        outcome.stored = kept.count
        return outcome
    }

    // MARK: AI

    private func runScout(engine: AIEngine, followed: [TeamInfo], names: NameResolver, now: Date) async -> Int {
        let drafts = ((try? context.fetch(FetchDescriptor<NewsItem>())) ?? []).map { $0.draft }
        let excluded = Set(deps.catalogue.aiExcludedPublishers)
        let service = ScoutReportService(engine: engine, excludedPublishers: excluded)
        let old = (try? context.fetch(FetchDescriptor<AIDigest>())) ?? []
        var reports: [[ScoutItem]] = []
        var label = ""
        var model = ""
        var written = 0
        settings.lastAIError = nil

        for team in followed {
            let result = await service.report(team: team, items: drafts, names: names, now: now)
            for digest in old where digest.kind == DigestKind.scout && digest.teamSlug == team.slug {
                context.delete(digest)
            }
            switch result {
            case .success(let outcome):
                context.insert(AIDigest(teamSlug: team.slug, created: now, provider: outcome.providerLabel, model: outcome.model, kind: DigestKind.scout, items: outcome.items))
                reports.append(outcome.items)
                label = outcome.providerLabel
                model = outcome.model
                written += 1
                if team.slug == followed.first?.slug, let strong = outcome.items.first(where: { $0.confidenceValue == .strong }) {
                    deps.notifier.bigRumour(club: names.name(team.slug, fallback: team.shortName), headline: strong.headline)
                }
            case .failure(let error):
                // An empty digest records that the scout looked and found nothing solid.
                if error == .validationFailed {
                    context.insert(AIDigest(teamSlug: team.slug, created: now, provider: "", model: "", kind: DigestKind.scout, items: []))
                } else {
                    settings.lastAIError = error.plainMessage
                }
            }
        }
        for digest in old where digest.kind == DigestKind.scout && digest.teamSlug == nil {
            context.delete(digest)
        }
        context.insert(AIDigest(teamSlug: nil, created: now, provider: label, model: model, kind: DigestKind.scout, items: ScoutReportService.merge(reports)))

        if settings.briefingEnabled, let club = followed.first(where: { $0.slug == settings.activeClub }) ?? followed.first {
            let since = settings.lastEditionDate ?? now.addingTimeInterval(-24 * 3600)
            let briefing = await BriefingService(engine: engine, excludedPublishers: excluded).briefing(team: club, items: drafts, since: min(since, now.addingTimeInterval(-12 * 3600)), names: names)
            for digest in old where digest.kind == DigestKind.briefing {
                context.delete(digest)
            }
            if case .success(let outcome) = briefing {
                context.insert(AIDigest(teamSlug: club.slug, created: now, provider: outcome.providerLabel, model: outcome.model, kind: DigestKind.briefing, items: outcome.items))
            }
        }
        try? context.save()
        return written
    }

    // MARK: Widgets and reminders

    func writeWidgetSnapshot(infos: [TeamInfo], names: NameResolver, season: String, now: Date) {
        guard let primarySlug = settings.favourites.first, let primary = infos.first(where: { $0.slug == primarySlug }) else { return }
        let matches = ((try? context.fetch(FetchDescriptor<Match>())) ?? []).map { $0.record }
        let tables = LeagueTables.compute(matches: matches, adjustments: settings.adjustments, season: season)
        let news = ((try? context.fetch(FetchDescriptor<NewsItem>())) ?? []).filter { $0.teamSlugs.contains(primarySlug) }.sorted { $0.published > $1.published }
        let digests = ((try? context.fetch(FetchDescriptor<AIDigest>())) ?? []).filter { $0.kind == DigestKind.scout && $0.teamSlug == primarySlug }
        let digest = digests.max { $0.created < $1.created }

        var next: WidgetSnapshot.NextMatch?
        if let match = LeagueTables.nextMatch(for: primarySlug, matches: matches, now: now) {
            let isHome = match.homeSlug == primarySlug
            let opponentSlug = isHome ? match.awaySlug : match.homeSlug
            next = WidgetSnapshot.NextMatch(
                opponent: names.name(opponentSlug, fallback: isHome ? match.awayName : match.homeName),
                isHome: isHome,
                kickOff: match.date,
                hasTime: match.hasTime,
                competition: (Competition(rawValue: match.competition) ?? .other).tag
            )
        }
        var lines: [WidgetSnapshot.ScoutLine] = []
        var isAI = false
        if let items = digest?.items, !items.isEmpty {
            lines = items.prefix(2).map { WidgetSnapshot.ScoutLine(headline: $0.headline, confidence: $0.confidence) }
            isAI = true
        } else {
            lines = news.filter { $0.kind == NewsKind.gossip }.prefix(2).map { WidgetSnapshot.ScoutLine(headline: $0.title, confidence: nil) }
        }
        let snapshot = WidgetSnapshot(
            updated: now,
            clubName: names.name(primarySlug, fallback: primary.shortName),
            clubCode: primary.code,
            founded: primary.founded,
            primaryHex: primary.primaryHex,
            secondaryHex: primary.secondaryHex,
            positionText: LeagueTables.positionText(slug: primarySlug, leagueCode: primary.leagueCode, tables: tables),
            nextMatch: next,
            headline: news.first.map { WidgetSnapshot.Headline(title: $0.title, source: $0.source, published: $0.published, isGossip: $0.kind == NewsKind.gossip) },
            scoutLines: lines,
            scoutIsAI: isAI,
            aiProviderLabel: isAI ? digest?.provider : nil
        )
        deps.saveWidgetSnapshot(snapshot)
    }

    private func scheduleMatchdayReminders(followedSlugs: Set<String>, names: NameResolver, now: Date) {
        let matches = ((try? context.fetch(FetchDescriptor<Match>())) ?? []).map { $0.record }
        let upcoming = matches
            .filter { $0.hasTime && !$0.isPlayed && $0.date > now && (followedSlugs.contains($0.homeSlug) || followedSlugs.contains($0.awaySlug)) }
            .sorted { $0.date < $1.date }
            .prefix(20)
            .map { match in
                (id: match.key, title: "\(names.name(match.homeSlug, fallback: match.homeName)) v \(names.name(match.awaySlug, fallback: match.awayName))", kickOff: match.date)
            }
        deps.notifier.scheduleMatchday(Array(upcoming))
    }
}

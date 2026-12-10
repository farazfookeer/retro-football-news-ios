import Foundation
import Observation
import SwiftData
import SwiftUI
import WidgetKit

/// Every screen the game window can show.
enum Screen: Hashable {
    case inbox, gossip, leagueNews, fixtures, results, tables, sources
    case settings, aiSettings, teamColours, picker, addFeed, gallery
    case message(String)

    var title: String {
        switch self {
        case .inbox: return L("News Inbox")
        case .gossip: return L("Transfer Gossip")
        case .leagueNews: return L("League News")
        case .fixtures: return L("Fixtures")
        case .results: return L("Results")
        case .tables: return L("League Tables")
        case .sources: return L("Sources")
        case .settings: return L("Settings")
        case .aiSettings: return L("AI Settings")
        case .teamColours: return L("Team Colours")
        case .picker: return L("Select Clubs to Monitor")
        case .addFeed: return L("Add Feed")
        case .gallery: return L("Design Gallery")
        case .message: return L("Message")
        }
    }

    var stripTitle: String {
        switch self {
        case .inbox: return L("Inbox")
        case .gossip: return L("Gossip")
        case .leagueNews: return L("League News")
        case .fixtures: return L("Fixtures")
        case .results: return L("Results")
        case .tables: return L("Tables")
        case .sources: return L("Sources")
        default: return title
        }
    }

    /// The main screens, in the order the bottom strip and the Continue button use.
    static let cycle: [Screen] = [.inbox, .gossip, .leagueNews, .fixtures, .results, .tables, .sources]
}

@Observable
@MainActor
final class AppState {
    static let shared = AppState(container: AppState.makeContainer(inMemory: false), settings: AppSettings())

    let container: ModelContainer
    let settings: AppSettings
    let overlays = OverlayCenter()
    let engine: AIEngine
    @ObservationIgnored var http: HTTPClient = URLSessionHTTPClient()

    private(set) var teams: [Team] = []
    private(set) var teamInfos: [TeamInfo] = []
    private(set) var matches: [MatchRecord] = []
    private(set) var news: [NewsItem] = []
    private(set) var feeds: [Feed] = []
    private(set) var digests: [AIDigest] = []
    private(set) var tables: [String: [TableRow]] = [:]
    var availability: AIAvailabilityState = .deviceNotEligible
    private(set) var isRefreshing = false
    @ObservationIgnored private var sampleRequested = false
    var lastAIError: String?

    private(set) var screen: Screen = .inbox
    private var backStack: [Screen] = []
    private var forwardStack: [Screen] = []
    var selectedLink: String?
    var safariURL: URL?
    var tablesLeague: String = "ENG"

    var context: ModelContext { container.mainContext }

    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static func makeContainer(inMemory: Bool) -> ModelContainer {
        let schema = Schema([League.self, Team.self, Feed.self, NewsItem.self, Match.self, AIDigest.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory || isRunningTests)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // A store that cannot be opened is replaced by an in-memory one so the app still runs.
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            // swiftlint:disable:next force_try
            return try! ModelContainer(for: schema, configurations: [fallback])
        }
    }

    init(container: ModelContainer, settings: AppSettings, secrets: SecretStore = Keychain.shared) {
        self.container = container
        self.settings = settings
        engine = AIEngine(settings: { settings.aiSettings }, secrets: secrets)
        bootstrap()
    }

    // MARK: Loading

    /// Seeds the clubs and leagues from the bundle and loads everything into memory.
    func bootstrap() {
        let bundled = Self.bundledTeams()
        let existing = (try? context.fetch(FetchDescriptor<Team>())) ?? []
        let bySlug = Dictionary(existing.map { ($0.slug, $0) }, uniquingKeysWith: { a, _ in a })
        for info in bundled {
            if let team = bySlug[info.slug] {
                // League membership and file names always follow the bundle; colours, classic names
                // and calendar addresses are the user's once edited.
                if team.leagueCode != info.leagueCode { team.leagueCode = info.leagueCode }
                if team.matchFileName != info.matchFileName { team.matchFileName = info.matchFileName }
                if team.aliases != info.aliases { team.aliases = info.aliases }
                if team.localNames != info.localNames { team.localNames = info.localNames }
                if team.nicknames != info.nicknames { team.nicknames = info.nicknames }
            } else {
                context.insert(Team(info: info))
            }
        }
        let leagues = (try? context.fetch(FetchDescriptor<League>())) ?? []
        for info in LeagueInfo.all where !leagues.contains(where: { $0.code == info.code }) {
            context.insert(League(code: info.code, name: info.name))
        }
        try? context.save()
        syncFollowFlags()
        availability = engine.availability()
        reload()
        if let active = activeTeam ?? primaryTeam { tablesLeague = active.leagueCode }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoScoutReport") { insertDemoScoutReport() }
        #endif
    }

    #if DEBUG
    /// Debug builds only, behind the `-demoScoutReport` launch argument: fills the Scout Report with
    /// items built straight from stored gossip so its layout can be checked where no AI can run.
    /// The badge reads "AI · demo", so it can never be mistaken for a real report.
    private func insertDemoScoutReport() {
        for digest in digests where digest.kind == DigestKind.scout { context.delete(digest) }
        var reports: [[ScoutItem]] = []
        for team in followed {
            let gossip = news.filter { $0.kind == NewsKind.gossip && $0.teamSlugs.contains(team.slug) }.prefix(3)
            let items = gossip.map { item -> ScoutItem in
                let sources = Set([item.source] + item.alsoReportedBy).count
                return ScoutItem(
                    headline: item.title,
                    blurb: "Demo item for layout checks. \(item.source) carries this story.",
                    confidence: Confidence.forSourceCount(sources).rawValue,
                    sourceLinks: [item.link],
                    teamSlug: team.slug
                )
            }
            reports.append(Array(items))
            context.insert(AIDigest(teamSlug: team.slug, created: Date(), provider: "demo", model: "demo", kind: DigestKind.scout, items: Array(items)))
        }
        context.insert(AIDigest(teamSlug: nil, created: Date(), provider: "demo", model: "demo", kind: DigestKind.scout, items: ScoutReportService.merge(reports)))
        try? context.save()
        reload()
    }
    #endif

    static func bundledTeams(bundle: Bundle = .main) -> [TeamInfo] {
        guard let url = bundle.url(forResource: "Teams", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([TeamInfo].self, from: data)
        else { return [] }
        return list
    }

    /// Re-reads everything from the store and recomputes the tables.
    func reload() {
        teams = ((try? context.fetch(FetchDescriptor<Team>())) ?? []).sorted { $0.shortName < $1.shortName }
        teamInfos = teams.map { $0.info }
        matches = ((try? context.fetch(FetchDescriptor<Match>())) ?? []).map { $0.record }.sorted { $0.date < $1.date }
        news = ((try? context.fetch(FetchDescriptor<NewsItem>())) ?? []).sorted { $0.published > $1.published }
        feeds = ((try? context.fetch(FetchDescriptor<Feed>())) ?? []).sorted { $0.name < $1.name }
        digests = ((try? context.fetch(FetchDescriptor<AIDigest>())) ?? []).sorted { $0.created > $1.created }
        tables = LeagueTables.compute(matches: matches, adjustments: settings.adjustments, season: season)
    }

    var season: String { SeasonResolver.season(for: Date()) }

    // MARK: Clubs and names

    var names: NameResolver { NameResolver(teams: teamInfos, classic: settings.classicNames) }

    func team(_ slug: String?) -> Team? {
        guard let slug else { return nil }
        return teams.first { $0.slug == slug }
    }

    /// Followed clubs in the user's order; the first is the primary club.
    var followed: [Team] { settings.favourites.compactMap { team($0) } }
    var primaryTeam: Team? { followed.first }
    var activeTeam: Team? { team(settings.activeClub) }
    /// The club whose colours paint the header: the active club, or the primary club for "All favourites".
    var headerTeam: Team? { activeTeam ?? primaryTeam }
    var followedLeagueCodes: [String] {
        let codes = Set(followed.map { $0.leagueCode })
        return LeagueInfo.all.map { $0.code }.filter { codes.contains($0) }
    }

    func displayName(_ slug: String, fallback: String? = nil) -> String {
        names.name(slug, fallback: fallback)
    }

    func positionText(for team: Team) -> String {
        LeagueTables.positionText(slug: team.slug, leagueCode: team.leagueCode, tables: tables)
    }

    func position(of team: Team) -> Int? {
        LeagueTables.position(of: team.slug, leagueCode: team.leagueCode, tables: tables)
    }

    func nextMatch(for slug: String) -> MatchRecord? {
        LeagueTables.nextMatch(for: slug, matches: matches, now: Date())
    }

    func managerLine(for team: Team) -> String {
        let manager = settings.managerName.trimmingCharacters(in: .whitespaces)
        let managerName = manager.isEmpty ? L("You") : manager
        var parts = [L("Manager: \(managerName)"), positionText(for: team)]
        if let next = nextMatch(for: team.slug) {
            let opponent = next.homeSlug == team.slug ? next.awaySlug : next.homeSlug
            let fallback = next.homeSlug == team.slug ? next.awayName : next.homeName
            let opponentName = displayName(opponent, fallback: fallback)
            parts.append(L("Next: \(opponentName)"))
        }
        return parts.joined(separator: " | ")
    }

    private func syncFollowFlags() {
        let favourites = settings.favourites
        for team in (try? context.fetch(FetchDescriptor<Team>())) ?? [] {
            let followed = favourites.contains(team.slug)
            if team.isFollowed != followed { team.isFollowed = followed }
            let primary = favourites.first == team.slug
            if team.isPrimary != primary { team.isPrimary = primary }
        }
        let codes = Set(favourites.compactMap { slug in teams.first { $0.slug == slug }?.leagueCode })
        for league in (try? context.fetch(FetchDescriptor<League>())) ?? [] {
            let followed = codes.contains(league.code)
            if league.isFollowed != followed { league.isFollowed = followed }
        }
        try? context.save()
    }

    /// Ticks or unticks a club. Favourites are capped at five across all leagues.
    func toggleFollow(_ slug: String) {
        var favourites = settings.favourites
        if let index = favourites.firstIndex(of: slug) {
            favourites.remove(at: index)
            if settings.activeClub == slug { settings.activeClub = nil }
        } else {
            guard favourites.count < AppSettings.maxFavourites else {
                overlays.alert(title: AppName.title(), text: L("You can monitor up to 5 clubs. Untick one before adding another."))
                return
            }
            favourites.append(slug)
        }
        settings.favourites = favourites
        syncFollowFlags()
        FeedCatalogue.load().sync(context: context, followed: followed.map { $0.info })
        reload()
    }

    func makePrimary(_ slug: String) {
        var favourites = settings.favourites.filter { $0 != slug }
        favourites.insert(slug, at: 0)
        settings.favourites = favourites
        syncFollowFlags()
        reload()
    }

    func moveFavourite(_ slug: String, by offset: Int) {
        var favourites = settings.favourites
        guard let index = favourites.firstIndex(of: slug) else { return }
        let target = index + offset
        guard favourites.indices.contains(target) else { return }
        favourites.swapAt(index, target)
        settings.favourites = favourites
        syncFollowFlags()
        reload()
    }

    /// Chooses a club in the switcher (nil = "All favourites"). Sets header colours, default
    /// filters and the league shown on the Tables screen.
    func setActiveClub(_ slug: String?) {
        settings.activeClub = slug
        if let team = team(slug) { tablesLeague = team.leagueCode }
    }

    // MARK: Navigation (Back and Forward with history, like the game)

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    func go(_ target: Screen) {
        guard target != screen else { return }
        overlays.popup = nil
        backStack.append(screen)
        if backStack.count > 50 { backStack.removeFirst() }
        forwardStack.removeAll()
        screen = target
    }

    func back() {
        guard let previous = backStack.popLast() else { return }
        overlays.popup = nil
        forwardStack.append(screen)
        screen = previous
    }

    func forward() {
        guard let next = forwardStack.popLast() else { return }
        overlays.popup = nil
        backStack.append(screen)
        screen = next
    }

    /// The Continue button cycles through the main screens.
    func continueToNext() {
        let cycle = Screen.cycle
        if let index = cycle.firstIndex(of: screen) {
            go(cycle[(index + 1) % cycle.count])
        } else {
            go(.inbox)
        }
    }

    // MARK: News

    func item(link: String) -> NewsItem? { news.first { $0.link == link } }

    func markRead(_ item: NewsItem) {
        guard !item.isRead else { return }
        item.isRead = true
        try? context.save()
    }

    func unreadCount(for slug: String) -> Int {
        news.filter { !$0.isRead && $0.teamSlugs.contains(slug) && $0.kind != NewsKind.league }.count
    }

    func open(_ link: String) {
        guard let url = URL(string: link), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return }
        safariURL = url
    }

    func latestDigest(kind: String, teamSlug: String?) -> AIDigest? {
        digests.first { $0.kind == kind && $0.teamSlug == teamSlug }
    }

    // MARK: Refresh

    func refresh(trigger: RefreshTrigger = .manual) {
        guard !isRefreshing else { return }
        isRefreshing = true
        overlays.processing = ProcessingState(step: L("Loading fixtures"), progress: 0)
        Task {
            await runPipeline(trigger: trigger, showProgress: true)
            overlays.processing = nil
            isRefreshing = false
            if sampleRequested {
                sampleRequested = false
                skipWithSampleData()
            }
        }
    }

    @discardableResult
    func runPipeline(trigger: RefreshTrigger, showProgress: Bool) async -> RefreshReport {
        availability = engine.availability()
        let deps = RefreshDependencies(
            http: http,
            engine: engine,
            notifier: LocalNotifier(settings: settings),
            reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() },
            canRunBackgroundAI: { RefreshScheduler.batteryAllowsBackgroundAI() }
        )
        let pipeline = RefreshPipeline(context: context, settings: settings, deps: deps)
        let report = await pipeline.run(trigger: trigger) { [overlays] step, fraction in
            if showProgress { overlays.processing = ProcessingState(step: step, progress: fraction) }
        }
        reload()
        RefreshScheduler.schedule(settings: settings)
        return report
    }

    /// Called by the system for the scheduled background refresh.
    func backgroundRefresh() async {
        guard settings.onboarded, !isRefreshing else { return }
        isRefreshing = true
        await runPipeline(trigger: .background, showProgress: false)
        isRefreshing = false
    }

    /// Refreshes on launch or return to the foreground if a scheduled edition has been missed.
    func refreshIfDue(now: Date = Date()) {
        guard settings.onboarded, !Self.isRunningTests, !isRefreshing else { return }
        availability = engine.availability()
        guard let last = settings.lastEditionDate else {
            refresh()
            return
        }
        let nextAfterLast = RefreshScheduler.nextRefreshDate(after: last, morningMinutes: settings.morningMinutes, eveningMinutes: settings.eveningMinutes)
        if now >= nextAfterLast { refresh() }
    }

    /// Loads only the league files, so the club picker can show today's positions before anything is followed.
    func loadTablesForPicker() {
        guard !Self.isRunningTests, !isRefreshing, tables.isEmpty else { return }
        refresh()
    }

    var editionMeta: String {
        if settings.sampleMode { return L("Sample data") }
        guard let date = settings.lastEditionDate else { return L("No edition yet") }
        // Worked out from the time, not the stored label, so it follows the app's language.
        let label = Wording.editionLabel(for: date)
        let time = Wording.time(date)
        if Calendar.current.isDateInToday(date) { return L("\(label), updated \(time)") }
        let day = Wording.shortDay(date)
        return L("\(label), updated \(day) \(time)")
    }

    var matchDataMeta: String {
        if settings.sampleMode { return L("Sample match data") }
        guard let date = settings.matchDataAsOf else { return L("No match data yet") }
        let day = Wording.dayMonthYear(date)
        return L("Match data as of \(day)")
    }

    // MARK: Feeds

    func setFeed(_ feed: Feed, enabled: Bool) {
        feed.isEnabled = enabled
        try? context.save()
        reload()
    }

    func removeFeed(_ feed: Feed) {
        context.delete(feed)
        try? context.save()
        reload()
    }

    /// Checks a pasted address really is a feed before saving it.
    func addUserFeed(url text: String, name: String, scope: String, teamSlug: String?, leagueCode: String?, language: String) async -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return L("Enter a full feed address starting with https://")
        }
        if feeds.contains(where: { $0.url == trimmed }) { return L("That feed is already on the list.") }
        let outcome = await FeedFetcher(http: http).fetch(url: trimmed, etag: nil, lastModified: nil)
        switch outcome {
        case .failed(let message):
            return message
        case .notModified, .items:
            var count = 0
            if case .items(let items, _, _) = outcome { count = items.count }
            let label = name.trimmingCharacters(in: .whitespaces)
            let feed = Feed(
                url: trimmed, name: label.isEmpty ? (url.host ?? L("My feed")) : label, scope: scope, teamSlug: teamSlug,
                leagueCode: leagueCode ?? team(teamSlug)?.leagueCode, language: language, isEnabled: true, isUserAdded: true,
                publisher: label.isEmpty ? (url.host ?? L("My feed")) : label
            )
            feed.lastItemCount = count
            context.insert(feed)
            try? context.save()
            reload()
            return nil
        }
    }

    // MARK: Editing clubs

    func saveTeamEdits() {
        try? context.save()
        reload()
    }

    // MARK: AI

    var aiBadgeLabel: String? {
        switch engine.currentRoute {
        case .onDevice: return AIProviderKind.appleOnDevice.displayName
        case .cloud(let kind): return kind.displayName
        case .none: return nil
        }
    }

    func translate(_ item: NewsItem) async {
        let result = await TranslateService(engine: engine).translate(title: item.title, language: item.language)
        switch result {
        case .success(let run):
            item.translatedTitle = run.value
            try? context.save()
        case .failure(let error):
            overlays.alert(title: L("Translate"), text: error.plainMessage)
        }
    }

    // MARK: Sample data and reset

    /// "Skip, use sample data" during onboarding. If a refresh is still running (the picker loads
    /// the league files for its positions), the sample is installed as soon as that finishes, so the
    /// two never write to the store at the same time.
    func skipWithSampleData() {
        if isRefreshing {
            sampleRequested = true
            return
        }
        loadSampleData()
        finishOnboarding()
    }

    func loadSampleData() {
        guard let sample = SampleData.load() else { return }
        sample.install(into: context, now: Date())
        settings.favourites = sample.favourites
        settings.activeClub = sample.favourites.first
        settings.sampleMode = true
        syncFollowFlags()
        FeedCatalogue.load().sync(context: context, followed: followed.map { $0.info })
        reload()
        if let team = primaryTeam { tablesLeague = team.leagueCode }
    }

    func finishOnboarding() {
        settings.onboarded = true
        if settings.activeClub == nil { settings.activeClub = settings.favourites.first }
        if let team = activeTeam ?? primaryTeam { tablesLeague = team.leagueCode }
        screen = .inbox
        backStack.removeAll()
        forwardStack.removeAll()
        if !settings.sampleMode { refresh() }
    }

    /// "Reset app data": removes every stored item, preference and AI key, then returns to onboarding.
    func resetAppData() {
        for kind in AIProviderKind.cloud {
            engine.secrets.removeSecret(for: kind.keychainAccount)
        }
        engine.meter.reset()
        try? context.delete(model: NewsItem.self)
        try? context.delete(model: Match.self)
        try? context.delete(model: Feed.self)
        try? context.delete(model: AIDigest.self)
        try? context.delete(model: Team.self)
        try? context.delete(model: League.self)
        try? context.save()
        settings.resetAll()
        settings.onboarded = false
        settings.sampleMode = false
        settings.favourites = []
        settings.activeClub = nil
        settings.lastEditionDate = nil
        settings.lastEditionLabel = ""
        settings.matchDataAsOf = nil
        settings.matchFileETags = [:]
        settings.matchFileStatus = [:]
        settings.missingCompetitions = []
        settings.unmatchedNames = []
        settings.adjustmentsJSON = ""
        settings.classicNames = true
        settings.scanlines = false
        settings.clickSound = false
        settings.managerName = ""
        settings.aiModeStorage = "auto"
        settings.aiModels = [:]
        settings.compatibleBaseURL = ""
        settings.dailyCap = AIUsageMeter.defaultDailyCap
        backStack.removeAll()
        forwardStack.removeAll()
        screen = .inbox
        bootstrap()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

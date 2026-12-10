import Foundation
@testable import Manager0001

/// Shared helpers for the unit tests. No test touches the network or a real AI key.
enum Fixtures {
    /// The bundled club list, read from the host app's bundle.
    static let teams: [TeamInfo] = {
        guard let url = Bundle.main.url(forResource: "Teams", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([TeamInfo].self, from: data)
        else { return [] }
        return list
    }()

    static let directory = TeamDirectory(teams: teams)

    static func team(_ slug: String) -> TeamInfo {
        teams.first { $0.slug == slug }!
    }

    static func date(_ text: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text) ?? Date(timeIntervalSince1970: 0)
    }

    static func day(_ offset: Int) -> Date {
        date("2026-09-01T12:00:00Z").addingTimeInterval(Double(offset) * 86_400)
    }

    /// A played league match between two made-up or real slugs.
    static func match(_ home: String, _ homeGoals: Int?, _ awayGoals: Int?, _ away: String, day offset: Int = 0, league: String = "ENG") -> MatchRecord {
        MatchRecord(
            competition: Competition.league.rawValue, leagueCode: league, season: "2026-27", round: "Matchday 1",
            stage: MatchStage.league, date: day(offset), hasTime: false, homeSlug: home, awaySlug: away,
            homeName: home.uppercased(), awayName: away.uppercased(), homeGoals: homeGoals, awayGoals: awayGoals
        )
    }

    static func feed(scope: String, team: String? = nil, league: String? = nil, language: String = "en") -> FeedRef {
        FeedRef(url: "https://example.com/\(scope)", name: "Test", publisher: "Test", scope: scope, teamSlug: team, leagueCode: league, language: language)
    }

    static func draft(_ title: String, link: String, source: String, hoursAgo: Double = 1, kind: String = NewsKind.news, teams: [String] = ["liverpool"], now: Date = Date()) -> NewsDraft {
        NewsDraft(link: link, title: title, summary: "", source: source, published: now.addingTimeInterval(-hoursAgo * 3600), language: "en", kind: kind, teamSlugs: teams, leagueCode: "ENG")
    }
}

/// Canned HTTP answers keyed by a piece of the URL.
final class MockHTTPClient: HTTPClient, @unchecked Sendable {
    struct Call {
        var url: String
        var etag: String?
    }

    private let lock = NSLock()
    private var routes: [(match: String, response: HTTPResponse)] = []
    private var failures: [(match: String, error: URLError)] = []
    private(set) var calls: [Call] = []
    var failEverythingOffline = false

    func respond(to match: String, status: Int = 200, body: String = "", etag: String? = nil) {
        lock.lock()
        routes.append((match, HTTPResponse(status: status, data: Data(body.utf8), etag: etag, lastModified: nil)))
        lock.unlock()
    }

    func get(_ url: URL, etag: String?, lastModified: String?, timeout: TimeInterval) async throws -> HTTPResponse {
        lock.lock()
        calls.append(Call(url: url.absoluteString, etag: etag))
        let offline = failEverythingOffline
        let route = routes.last { url.absoluteString.contains($0.match) }
        lock.unlock()
        if offline { throw URLError(.notConnectedToInternet) }
        guard let route else {
            return HTTPResponse(status: 404, data: Data(), etag: nil, lastModified: nil)
        }
        // A matching ETag gets "not modified", as a real server would answer.
        if let etag, let stored = route.response.etag, etag == stored {
            return HTTPResponse(status: 304, data: Data(), etag: stored, lastModified: nil)
        }
        return route.response
    }

    func calls(containing text: String) -> [Call] {
        lock.lock()
        defer { lock.unlock() }
        return calls.filter { $0.url.contains(text) }
    }
}

/// An AI provider that plays back scripted answers.
final class MockAIProvider: AIProvider {
    var script: [Result<String, AIError>]
    private(set) var calls = 0
    private(set) var lastUser = ""

    init(_ script: [Result<String, AIError>]) {
        self.script = script
    }

    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String {
        let index = min(calls, script.count - 1)
        calls += 1
        lastUser = user
        return try script[index].get()
    }
}

struct MockAITransport: AITransport {
    var status: Int
    var body: String
    var capture: (@Sendable (URL, [String: String], Data) -> Void)?

    func post(url: URL, headers: [String: String], body: Data, timeout: TimeInterval) async throws -> (status: Int, data: Data) {
        capture?(url, headers, body)
        return (status, Data(self.body.utf8))
    }
}

final class RecordingNotifier: Notifying {
    var editions: [(String, Int)] = []
    var results: [String] = []
    var rumours: [String] = []
    var matchdays = 0

    func editionReady(label: String, newStories: Int) { editions.append((label, newStories)) }
    func resultIn(_ text: String) { results.append(text) }
    func bigRumour(club: String, headline: String) { rumours.append(headline) }
    func scheduleMatchday(_ fixtures: [(id: String, title: String, kickOff: Date)]) { matchdays = fixtures.count }
}

extension UserDefaults {
    static func scratch() -> UserDefaults {
        let name = "tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}

import Foundation

/// One open match file the app looks for each refresh.
struct MatchFileTarget: Hashable {
    var competition: Competition
    var leagueCode: String?
    var urls: [URL]

    var label: String {
        if competition == .league { return LeagueInfo.name(for: leagueCode) }
        return competition.displayName
    }
}

enum MatchFileOutcome {
    case notModified
    case parsed(MatchFileResult, etag: String?, url: URL)
    case missing
    case failed(String)
}

/// Downloads openfootball `football.json` files: free, open, public-domain match data published as
/// static JSON on GitHub. No API key, no sign-up and no match data service.
///
/// These files are the fallback: leagues and the Champions League are tried on the fixture feed
/// first (see `FixtureFeedSource`) because the open files can lag weeks behind real results.
/// Domestic cups are only ever looked for here.
///
/// Verified on 2026-12-10:
///  - League files exist for all five leagues at `<season>/<code>.json` (codes en.1, es.1, it.1, de.1, fr.1).
///  - No 2026-27 file exists yet for the Champions League or any domestic cup, in this repository or in
///    the per-country openfootball repositories. The addresses tried below follow the names openfootball
///    has used before (for example `2024-25/uefa.cl.json`), so a file is picked up if one is published.
///    Until then those competitions show "no open data found" and rely on club calendars.
struct MatchFileSource {
    static let base = "https://raw.githubusercontent.com/openfootball/football.json/master"

    var http: HTTPClient
    var timeout: TimeInterval = 15

    static func leagueTarget(_ league: LeagueInfo, season: String) -> MatchFileTarget {
        MatchFileTarget(competition: .league, leagueCode: league.code, urls: urls(season: season, names: ["\(league.fileCode).json"]))
    }

    static func cupTarget(_ competition: Competition, season: String) -> MatchFileTarget {
        let names: [String]
        switch competition {
        case .championsLeague: names = ["uefa.cl.json", "cl.json"]
        case .faCup: names = ["en.facup.json", "en.cup.json"]
        case .eflCup: names = ["en.leaguecup.json", "en.eflcup.json"]
        case .copaDelRey: names = ["es.cup.json", "es.copa.json"]
        case .coppaItalia: names = ["it.cup.json", "it.coppa.json"]
        case .dfbPokal: names = ["de.cup.json", "de.pokal.json"]
        case .coupeDeFrance: names = ["fr.cup.json", "fr.coupe.json"]
        case .league, .other: names = []
        }
        return MatchFileTarget(competition: competition, leagueCode: nil, urls: urls(season: season, names: names))
    }

    private static func urls(season: String, names: [String]) -> [URL] {
        names.compactMap { URL(string: "\(base)/\(season)/\($0)") }
    }

    /// The files needed for the clubs being followed: one per league, the Champions League and each
    /// league's domestic cups.
    static func targets(leagueCodes: Set<String>, season: String) -> [MatchFileTarget] {
        var result: [MatchFileTarget] = []
        let leagues = LeagueInfo.all.filter { leagueCodes.contains($0.code) }
        for league in leagues {
            result.append(leagueTarget(league, season: season))
        }
        if !leagues.isEmpty {
            result.append(cupTarget(.championsLeague, season: season))
        }
        for league in leagues {
            for cup in league.cupCompetitions {
                result.append(cupTarget(cup, season: season))
            }
        }
        return result
    }

    func load(_ target: MatchFileTarget, season: String, etags: [String: String], directory: TeamDirectory) async -> MatchFileOutcome {
        var lastFailure: String?
        var sawMissing = false
        for url in target.urls {
            do {
                let response = try await http.get(url, etag: etags[url.absoluteString], lastModified: nil, timeout: timeout)
                if response.status == 304 { return .notModified }
                if response.status == 404 {
                    sawMissing = true
                    continue
                }
                guard (200..<300).contains(response.status) else {
                    lastFailure = L("The server answered \(response.status).")
                    continue
                }
                let context: MatchFileContext
                if target.competition == .league, let league = LeagueInfo.find(target.leagueCode) {
                    context = .league(league, season: season)
                } else {
                    context = .cup(target.competition, season: season)
                }
                let result = try MatchFileParser.parse(data: response.data, context: context, directory: directory)
                return .parsed(result, etag: response.etag, url: url)
            } catch is MatchFileError {
                lastFailure = L("The match file could not be read.")
            } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost || error.code == .dataNotAllowed {
                return .failed(FeedFetcher.offlineMessage)
            } catch {
                lastFailure = L("The match file could not be reached.")
            }
        }
        if let lastFailure { return .failed(lastFailure) }
        return sawMissing || target.urls.isEmpty ? .missing : .failed(L("The match file could not be reached."))
    }

    /// When the season's files were last changed upstream, read from the repository's public commit
    /// list (metadata only, no key). Returns nil if it cannot be read; the caller then falls back to
    /// the date of the newest result in the files.
    func lastUpdate(season: String) async -> Date? {
        guard let url = URL(string: "https://api.github.com/repos/openfootball/football.json/commits?path=\(season)&per_page=1") else {
            return nil
        }
        guard let response = try? await http.get(url, etag: nil, lastModified: nil, timeout: 8),
              (200..<300).contains(response.status),
              let list = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
              let commit = list.first?["commit"] as? [String: Any],
              let committer = commit["committer"] as? [String: Any],
              let text = committer["date"] as? String
        else { return nil }
        return ISO8601DateFormatter().date(from: text)
    }
}

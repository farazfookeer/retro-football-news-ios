import Foundation
import SwiftData

/// The bundled list of news feeds (Resources/Feeds.json), kept as data so feeds can change
/// without code changes. Every address in the file was checked before it was shipped.
struct FeedCatalogue: Decodable {
    struct Template: Decodable {
        var id: String
        var name: String
        var publisher: String
        var url: String
        var scope: String
        var language: String
        var enabled: Bool
        var requires: String?
        var note: String?
    }

    struct Entry: Decodable {
        var url: String
        var name: String
        var publisher: String
        var leagueCode: String?
        var language: String
        var enabled: Bool
        var note: String?
    }

    struct Dropped: Decodable, Hashable {
        var url: String
        var reason: String
    }

    var verified: String
    var teamTemplates: [Template]
    var gossipTerms: [String: String]
    var league: [Entry]
    var gossip: [Entry]
    var aiExcludedPublishers: [String]
    /// At most this many stored news search items per followed club (newest kept).
    var searchItemCapPerClub: Int?
    var dropped: [Dropped]

    static func load(bundle: Bundle = .main) -> FeedCatalogue {
        guard let url = bundle.url(forResource: "Feeds", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalogue = try? JSONDecoder().decode(FeedCatalogue.self, from: data)
        else {
            return FeedCatalogue(verified: "", teamTemplates: [], gossipTerms: [:], league: [], gossip: [], aiExcludedPublishers: [], searchItemCapPerClub: nil, dropped: [])
        }
        return catalogue
    }

    /// The feeds generated for one followed club.
    func feeds(for team: TeamInfo) -> [Feed] {
        guard let league = LeagueInfo.find(team.leagueCode) else { return [] }
        var result: [Feed] = []
        for template in teamTemplates {
            var url = template.url
            if template.requires == "bbcSlug" {
                guard let slug = team.bbcSlug else { continue }
                url = url.replacingOccurrences(of: "{bbcSlug}", with: slug)
            }
            if template.requires == "guardianSlug" {
                guard let slug = team.guardianSlug else { continue }
                url = url.replacingOccurrences(of: "{guardianSlug}", with: slug)
            }
            let language = template.language == "local" ? league.language : template.language
            let hl = language == "en" ? "en-GB" : language
            let terms = gossipTerms[language] ?? gossipTerms["en"] ?? ""
            url = url
                .replacingOccurrences(of: "{query}", with: Self.encode(team.newsQuery))
                .replacingOccurrences(of: "{gossipTerms}", with: Self.encode(terms))
                .replacingOccurrences(of: "{hl}", with: hl)
                .replacingOccurrences(of: "{gl}", with: league.googleRegion)
                .replacingOccurrences(of: "{lang}", with: language)
            result.append(
                Feed(
                    url: url,
                    name: template.name.replacingOccurrences(of: "{team}", with: team.shortName),
                    scope: template.scope,
                    teamSlug: team.slug,
                    leagueCode: team.leagueCode,
                    language: language,
                    isEnabled: template.enabled,
                    publisher: template.publisher,
                    note: template.note
                )
            )
        }
        return result
    }

    private static func encode(_ text: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-_.~")
        return text
            .split(separator: " ")
            .map { $0.addingPercentEncoding(withAllowedCharacters: allowed) ?? String($0) }
            .joined(separator: "+")
    }

    /// Makes the stored feed rows match the clubs and leagues being followed. Bundled feeds for clubs
    /// and leagues that are no longer followed are removed; feeds the user added are never touched,
    /// and neither is the on/off choice the user made for a feed that stays.
    @MainActor
    func sync(context: ModelContext, followed: [TeamInfo]) {
        let existing = (try? context.fetch(FetchDescriptor<Feed>())) ?? []
        var byURL = Dictionary(existing.map { ($0.url, $0) }, uniquingKeysWith: { a, _ in a })
        var wanted: [Feed] = []
        let leagues = Set(followed.map { $0.leagueCode })

        for team in followed {
            wanted += feeds(for: team)
        }
        for entry in league where entry.leagueCode.map(leagues.contains) ?? false {
            wanted.append(Feed(url: entry.url, name: entry.name, scope: "league", leagueCode: entry.leagueCode, language: entry.language, isEnabled: entry.enabled, publisher: entry.publisher, note: entry.note))
        }
        if !followed.isEmpty {
            for entry in gossip {
                wanted.append(Feed(url: entry.url, name: entry.name, scope: "gossip", leagueCode: entry.leagueCode, language: entry.language, isEnabled: entry.enabled, publisher: entry.publisher, note: entry.note))
            }
        }

        let wantedURLs = Set(wanted.map { $0.url })
        for feed in wanted where byURL[feed.url] == nil {
            context.insert(feed)
            byURL[feed.url] = feed
        }
        for feed in existing where !feed.isUserAdded && !wantedURLs.contains(feed.url) {
            context.delete(feed)
        }
        try? context.save()
    }
}

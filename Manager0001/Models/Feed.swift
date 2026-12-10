import Foundation
import SwiftData

@Model
final class Feed {
    @Attribute(.unique) var url: String
    var name: String // "BBC Sport: Liverpool"
    var scope: String // "team", "league", "gossip"
    var teamSlug: String?
    var leagueCode: String?
    var language: String // "en", "es", "it", "de", "fr"
    var isEnabled: Bool
    var isUserAdded: Bool
    var lastFetched: Date?
    var lastItemCount: Int
    var lastError: String?
    var etag: String?
    var lastModified: String?
    var publisher: String // source name shown on items, e.g. "BBC Sport"
    var note: String? // terms note shown on the Sources screen

    init(
        url: String, name: String, scope: String, teamSlug: String? = nil, leagueCode: String? = nil,
        language: String = "en", isEnabled: Bool = true, isUserAdded: Bool = false, publisher: String = "",
        note: String? = nil
    ) {
        self.url = url
        self.name = name
        self.scope = scope
        self.teamSlug = teamSlug
        self.leagueCode = leagueCode
        self.language = language
        self.isEnabled = isEnabled
        self.isUserAdded = isUserAdded
        self.lastItemCount = 0
        self.publisher = publisher.isEmpty ? name : publisher
        self.note = note
    }

    var snapshot: FeedRef {
        FeedRef(url: url, name: name, publisher: publisher, scope: scope, teamSlug: teamSlug, leagueCode: leagueCode, language: language)
    }
}

/// Plain value copy of a feed for the pure pipeline steps.
struct FeedRef: Hashable {
    var url: String
    var name: String
    var publisher: String
    var scope: String
    var teamSlug: String?
    var leagueCode: String?
    var language: String
}

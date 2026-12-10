import Foundation
import SwiftData

@Model
final class NewsItem {
    @Attribute(.unique) var link: String
    var title: String
    var summary: String // the feed's own description, HTML stripped, max 280 chars. Never the article body.
    var source: String
    var published: Date
    var language: String
    var kind: String // "news", "gossip", "league"
    var teamSlugs: [String]
    var leagueCode: String?
    var isRead: Bool
    var alsoReportedBy: [String] // other sources carrying the same story (feeds the confidence rating)
    var translatedTitle: String? // filled on demand by the Translate button
    var fetched: Date

    init(draft: NewsDraft, fetched: Date = Date()) {
        link = draft.link
        title = draft.title
        summary = draft.summary
        source = draft.source
        published = draft.published
        language = draft.language
        kind = draft.kind
        teamSlugs = draft.teamSlugs
        leagueCode = draft.leagueCode
        isRead = false
        alsoReportedBy = draft.alsoReportedBy
        self.fetched = fetched
    }

    var draft: NewsDraft {
        NewsDraft(
            link: link, title: title, summary: summary, source: source, published: published, language: language,
            kind: kind, teamSlugs: teamSlugs, leagueCode: leagueCode, alsoReportedBy: alsoReportedBy
        )
    }
}

/// Plain value form of a news item, used by the parser, classifier, matcher and de-duper.
struct NewsDraft: Hashable, Codable {
    var link: String
    var title: String
    var summary: String
    var source: String
    var published: Date
    var language: String
    var kind: String
    var teamSlugs: [String]
    var leagueCode: String?
    var alsoReportedBy: [String] = []
}

enum NewsKind {
    static let news = "news"
    static let gossip = "gossip"
    static let league = "league"
}

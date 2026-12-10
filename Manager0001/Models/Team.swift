import Foundation
import SwiftData

@Model
final class Team {
    @Attribute(.unique) var slug: String // "liverpool"
    var name: String // "Liverpool FC"
    var shortName: String // modern short name, "Liverpool"
    var code: String // "LIV"
    var founded: Int?
    var leagueCode: String
    var primaryHex: String
    var secondaryHex: String
    var aliases: [String] // names that count anywhere, e.g. ["Liverpool FC", "LFC"]
    var localNames: [String] // short names that only count in the club's own feeds and its own league's feeds
    var nicknames: [String] // nicknames like "Reds" that only count inside the club's own feeds
    var classicName: String? // 2001/02 game-era display name, e.g. "Nott'm Forest" (Appendix A)
    var classicLongName: String? // e.g. "Nottingham Forest"
    var classicUnsure: Bool // the classic name needs confirming against an original data file
    var matchFileName: String // the club's exact name in the open match files, e.g. "Liverpool FC"
    var inClassicDatabase: Bool // false = no 2001/02 name; show the modern name with a "NEW" tag
    // The club's league is ALWAYS leagueCode (today's league). Never store or show 2001/02 divisions or positions.
    var newsQuery: String // search phrase for the per-club news search feed
    var bbcSlug: String?
    var guardianSlug: String?
    var calendarURL: String? // official club fixture calendar (.ics), pasted by the user or seeded after checking
    var isFollowed: Bool
    var isPrimary: Bool

    init(info: TeamInfo) {
        slug = info.slug
        name = info.name
        shortName = info.shortName
        code = info.code
        founded = info.founded
        leagueCode = info.leagueCode
        primaryHex = info.primaryHex
        secondaryHex = info.secondaryHex
        aliases = info.aliases
        localNames = info.localNames
        nicknames = info.nicknames
        classicName = info.classicName
        classicLongName = info.classicLongName
        classicUnsure = info.classicUnsure
        matchFileName = info.matchFileName
        inClassicDatabase = info.inClassicDatabase
        newsQuery = info.newsQuery
        bbcSlug = info.bbcSlug
        guardianSlug = info.guardianSlug
        calendarURL = info.calendarURL
        isFollowed = false
        isPrimary = false
    }

    var info: TeamInfo {
        TeamInfo(
            slug: slug, name: name, shortName: shortName, code: code, founded: founded, leagueCode: leagueCode,
            primaryHex: primaryHex, secondaryHex: secondaryHex, aliases: aliases, localNames: localNames,
            nicknames: nicknames, classicName: classicName, classicLongName: classicLongName,
            classicUnsure: classicUnsure, matchFileName: matchFileName, inClassicDatabase: inClassicDatabase,
            newsQuery: newsQuery, bbcSlug: bbcSlug, guardianSlug: guardianSlug, calendarURL: calendarURL
        )
    }

    /// Name to show, honouring the "Classic 2001/02 names" setting.
    func displayName(classic: Bool) -> String {
        if classic, inClassicDatabase, let classicName, !classicName.isEmpty { return classicName }
        return shortName
    }
}

/// Plain value copy of a club, as stored in Teams.json. Pure logic works on this, not on SwiftData objects.
struct TeamInfo: Codable, Hashable, Identifiable {
    var slug: String
    var name: String
    var shortName: String
    var code: String
    var founded: Int?
    var leagueCode: String
    var primaryHex: String
    var secondaryHex: String
    var aliases: [String]
    var localNames: [String]
    var nicknames: [String]
    var classicName: String?
    var classicLongName: String?
    var classicUnsure: Bool
    var matchFileName: String
    var inClassicDatabase: Bool
    var newsQuery: String
    var bbcSlug: String?
    var guardianSlug: String?
    var calendarURL: String?

    var id: String { slug }

    func displayName(classic: Bool) -> String {
        if classic, inClassicDatabase, let classicName, !classicName.isEmpty { return classicName }
        return shortName
    }
}

/// Resolves a club slug to the name the user has chosen to see (classic or modern).
struct NameResolver {
    var classic: Bool
    private var bySlug: [String: TeamInfo]

    init(teams: [TeamInfo], classic: Bool) {
        self.classic = classic
        bySlug = Dictionary(teams.map { ($0.slug, $0) }, uniquingKeysWith: { a, _ in a })
    }

    func team(_ slug: String) -> TeamInfo? { bySlug[slug] }

    func name(_ slug: String, fallback: String? = nil) -> String {
        if let team = bySlug[slug] { return team.displayName(classic: classic) }
        return fallback ?? slug
    }

    /// True when the club was not in the 2001/02 database and classic names are on.
    func isNew(_ slug: String) -> Bool {
        guard classic, let team = bySlug[slug] else { return false }
        return !team.inClassicDatabase
    }

    /// Modern name to display name, passed to the AI so its output uses the chosen names.
    var mapping: [String: String] {
        var result: [String: String] = [:]
        for team in bySlug.values {
            let shown = team.displayName(classic: classic)
            if shown != team.shortName { result[team.shortName] = shown }
        }
        return result
    }
}

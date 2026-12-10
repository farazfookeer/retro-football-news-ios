import Foundation
import SwiftData

/// The bundled sample: three leagues, six clubs, a part-season of invented matches and about 30
/// invented news and gossip items. Used by previews, tests and "Skip, use sample data".
/// Dates are stored as offsets so the sample always looks current.
struct SampleData: Decodable {
    struct SampleMatch: Decodable {
        var c: String
        var l: String?
        var r: String
        var s: String
        var d: Int
        var t: String
        var h: String
        var a: String
        var hg: Int?
        var ag: Int?
        var ht: String?
        var et: String?
        var pen: String?
        var leg: Int?
        var agg: String?
    }

    struct SampleNews: Decodable {
        var title: String
        var summary: String
        var source: String
        var hoursAgo: Int
        var language: String
        var kind: String
        var teamSlugs: [String]
        var leagueCode: String?
        var alsoReportedBy: [String]
        var link: String
    }

    var leagues: [String]
    var teams: [String]
    var favourites: [String]
    var matches: [SampleMatch]
    var news: [SampleNews]

    static func load(bundle: Bundle = .main) -> SampleData? {
        guard let url = bundle.url(forResource: "SampleData", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(SampleData.self, from: data)
    }

    func matchRecords(now: Date, directory: TeamDirectory) -> [MatchRecord] {
        let season = SeasonResolver.season(for: now)
        let utc = SeasonResolver.utcCalendar
        let today = utc.startOfDay(for: now)
        return matches.compactMap { sample in
            guard let day = utc.date(byAdding: .day, value: sample.d, to: today) else { return nil }
            let parts = utc.dateComponents([.year, .month, .day], from: day)
            let dateText = String(format: "%04d-%02d-%02d", parts.year ?? 2026, parts.month ?? 1, parts.day ?? 1)
            let competition = Competition(rawValue: sample.c) ?? .other
            let zone = LeagueInfo.find(sample.l)?.timeZoneID ?? competition.timeZoneID
            let (date, hasTime) = MatchFileParser.kickOff(date: dateText, time: sample.t.isEmpty ? nil : sample.t, timeZoneID: zone)
            guard let date else { return nil }
            func resolve(_ name: String) -> (String, String) {
                if let team = directory.team(name) { return (team.slug, team.shortName) }
                return (TextFold.slug(name), name)
            }
            let home = resolve(sample.h)
            let away = resolve(sample.a)
            return MatchRecord(
                competition: sample.c, leagueCode: sample.l, season: season, round: sample.r, stage: sample.s,
                date: date, hasTime: hasTime, homeSlug: home.0, awaySlug: away.0, homeName: home.1, awayName: away.1,
                homeGoals: sample.hg, awayGoals: sample.ag, halfTime: sample.ht, extraTime: sample.et,
                penalties: sample.pen, leg: sample.leg ?? 0, aggregate: sample.agg, source: MatchSource.sample
            )
        }
    }

    func newsDrafts(now: Date) -> [NewsDraft] {
        news.map { item in
            NewsDraft(
                link: item.link, title: item.title, summary: item.summary, source: item.source,
                published: now.addingTimeInterval(-Double(item.hoursAgo) * 3600), language: item.language,
                kind: item.kind, teamSlugs: item.teamSlugs, leagueCode: item.leagueCode, alsoReportedBy: item.alsoReportedBy
            )
        }
    }

    /// Writes the sample into the store, replacing any matches and news already there.
    @MainActor
    func install(into context: ModelContext, now: Date) {
        try? context.delete(model: Match.self)
        try? context.delete(model: NewsItem.self)
        try? context.delete(model: AIDigest.self)
        let infos = ((try? context.fetch(FetchDescriptor<Team>())) ?? []).map { $0.info }
        let directory = TeamDirectory(teams: infos)
        var seen: Set<String> = []
        for record in matchRecords(now: now, directory: directory) where seen.insert(record.key).inserted {
            context.insert(Match(record: record))
        }
        for draft in newsDrafts(now: now) {
            context.insert(NewsItem(draft: draft, fetched: now))
        }
        try? context.save()
    }
}

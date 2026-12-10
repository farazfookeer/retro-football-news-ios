import Foundation

/// Removes duplicate stories: first by link, then by normalised title similarity (token overlap
/// above 0.8). The earliest item is kept and the other sources are recorded as "also reported by",
/// which feeds the Scout Report confidence rating.
enum Deduper {
    static let threshold = 0.8

    /// - Parameter items: every candidate, existing items first so that stored stories are the ones kept.
    static func dedupe(_ items: [NewsDraft]) -> [NewsDraft] {
        var kept: [NewsDraft] = []
        var tokens: [Set<String>] = []
        var linkIndex: [String: Int] = [:]

        for item in items.sorted(by: { $0.published < $1.published }) {
            var item = item
            item.link = normaliseLink(item.link)
            if let index = linkIndex[item.link] {
                kept[index] = merged(kept[index], with: item)
                continue
            }
            let words = titleTokens(item.title)
            var duplicateOf: Int?
            if words.count >= 3 {
                for index in kept.indices where similarity(words, tokens[index]) > threshold {
                    duplicateOf = index
                    break
                }
            }
            if let index = duplicateOf {
                kept[index] = merged(kept[index], with: item)
                linkIndex[item.link] = index
            } else {
                kept.append(item)
                tokens.append(words)
                linkIndex[item.link] = kept.count - 1
            }
        }
        return kept
    }

    private static func merged(_ keep: NewsDraft, with other: NewsDraft) -> NewsDraft {
        var result = keep
        for slug in other.teamSlugs where !result.teamSlugs.contains(slug) {
            result.teamSlugs.append(slug)
        }
        for source in [other.source] + other.alsoReportedBy
        where source != result.source && !result.alsoReportedBy.contains(source) && !source.isEmpty {
            result.alsoReportedBy.append(source)
        }
        if other.kind == NewsKind.gossip { result.kind = NewsKind.gossip }
        if result.kind == NewsKind.league, other.kind == NewsKind.news { result.kind = NewsKind.news }
        if result.summary.isEmpty { result.summary = other.summary }
        if result.leagueCode == nil { result.leagueCode = other.leagueCode }
        return result
    }

    /// Drops tracking parameters so the same article from two feeds has one link.
    static func normaliseLink(_ link: String) -> String {
        guard var components = URLComponents(string: link), let query = components.queryItems, !query.isEmpty else {
            return link
        }
        let tracking: Set<String> = ["at_medium", "at_campaign", "at_format", "at_link_origin", "cmp", "ocid", "fbclid", "gclid"]
        let filtered = query.filter { item in
            let name = item.name.lowercased()
            return !tracking.contains(name) && !name.hasPrefix("utm_")
        }
        components.queryItems = filtered.isEmpty ? nil : filtered
        return components.string ?? link
    }

    static func titleTokens(_ title: String) -> Set<String> {
        Set(TextFold.key(title).split(separator: " ").map(String.init).filter { $0.count > 1 })
    }

    /// Jaccard overlap of two token sets.
    static func similarity(_ a: Set<String>, _ b: Set<String>) -> Double {
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        let common = a.intersection(b).count
        return Double(common) / Double(a.union(b).count)
    }
}

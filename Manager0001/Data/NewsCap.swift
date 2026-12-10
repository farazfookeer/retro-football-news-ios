import Foundation

/// Keeps news search feeds from flooding the inbox. A search feed returns up to 100 items per
/// query, and each club has two (news and gossip), so stored search items are capped per club.
enum NewsCap {
    static let defaultCap = 50

    /// True for items that came from the Google News search feeds.
    static func isSearchItem(_ link: String) -> Bool {
        URL(string: link)?.host?.lowercased() == "news.google.com"
    }

    /// Links to remove so that no followed club keeps more than `cap` search items.
    /// The newest items are kept. An item tagged to two followed clubs stays if it is within
    /// the cap for either of them. Items from publishers' own feeds are never touched.
    static func linksToDrop(items: [NewsDraft], followed: [String], cap: Int) -> Set<String> {
        guard cap > 0 else { return [] }
        let search = items.filter { isSearchItem($0.link) }
        var keep: Set<String> = []
        var considered: Set<String> = []
        for slug in followed {
            let mine = search.filter { $0.teamSlugs.contains(slug) }.sorted { $0.published > $1.published }
            for (index, item) in mine.enumerated() {
                considered.insert(item.link)
                if index < cap { keep.insert(item.link) }
            }
        }
        return considered.subtracting(keep)
    }
}

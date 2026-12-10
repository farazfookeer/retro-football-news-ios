import Foundation

/// Ties news items to clubs using modern names and aliases (news never uses the classic names).
/// Three tiers of names:
///  - `name`, `shortName` and `aliases` count in any feed;
///  - `localNames` (short everyday names that are also ordinary words or places, such as "Nice",
///    "Lens" or "Como") count only in the club's own feeds and feeds for its own league;
///  - `nicknames` (such as "Reds") count only inside that club's own feeds.
/// Matching is accent-insensitive, case-sensitive and on whole words, longest name first, so
/// "Inter Milan" is never also counted as "Milan".
struct TeamMatcher {
    private struct Candidate {
        var text: String
        var slug: String
    }

    private let teams: [TeamInfo]

    init(teams: [TeamInfo]) {
        self.teams = teams
    }

    func match(title: String, summary: String, feed: FeedRef?) -> [String] {
        var candidates: [Candidate] = []
        for team in teams {
            var names = [team.name] + team.aliases
            if let feed {
                if feed.teamSlug == team.slug || (feed.leagueCode != nil && feed.leagueCode == team.leagueCode) {
                    names += team.localNames
                }
                if feed.teamSlug == team.slug {
                    names += team.nicknames
                }
            }
            for name in Set(names) where name.count >= 2 {
                candidates.append(Candidate(text: TextFold.fold(name), slug: team.slug))
            }
        }
        candidates.sort { $0.text.count > $1.text.count }

        var text = Array(TextFold.fold(title + " . " + summary))
        var found: [String] = []
        for candidate in candidates {
            let needle = Array(candidate.text)
            var start = 0
            while let hit = Self.find(needle, in: text, from: start) {
                // Blank the matched span so shorter names cannot match inside it.
                for i in hit..<(hit + needle.count) { text[i] = "\u{1}" }
                if !found.contains(candidate.slug) { found.append(candidate.slug) }
                start = hit + needle.count
            }
        }
        if let own = feed?.teamSlug, !found.contains(own) {
            // An item in a club's own feed is about that club even when the headline does not name it.
            found.insert(own, at: 0)
        }
        return found
    }

    /// Whole-word search: the characters either side of the hit must not be letters or digits.
    private static func find(_ needle: [Character], in haystack: [Character], from: Int) -> Int? {
        guard !needle.isEmpty, haystack.count >= needle.count else { return nil }
        var i = from
        let last = haystack.count - needle.count
        while i <= last {
            if haystack[i] == needle[0] {
                var same = true
                var j = 1
                while j < needle.count {
                    if haystack[i + j] != needle[j] {
                        same = false
                        break
                    }
                    j += 1
                }
                if same {
                    let before = i == 0 ? nil : haystack[i - 1]
                    let after = i + needle.count >= haystack.count ? nil : haystack[i + needle.count]
                    let boundaryBefore = before.map { !($0.isLetter || $0.isNumber) } ?? true
                    let boundaryAfter = after.map { !($0.isLetter || $0.isNumber) } ?? true
                    if boundaryBefore, boundaryAfter { return i }
                }
            }
            i += 1
        }
        return nil
    }
}

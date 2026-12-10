import Foundation

/// Text helpers shared by the parsers and matchers.
enum TextFold {
    /// Removes accents and normalises quotes, keeping case.
    static func fold(_ text: String) -> String {
        text
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Lower-case, accent-free, punctuation-free key for loose name comparison.
    static func key(_ text: String) -> String {
        let folded = fold(text).lowercased()
        let cleaned = folded.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(cleaned).split(separator: " ").joined(separator: " ")
    }

    /// URL-style slug for clubs that are not in Teams.json, e.g. "FC Porto" becomes "porto".
    static func slug(_ name: String) -> String {
        let drop: Set<String> = ["fc", "cf", "afc", "sc", "ac", "as", "ss", "club", "de", "the"]
        let words = key(name).split(separator: " ").map(String.init)
        let kept = words.filter { !drop.contains($0) }
        let final = kept.isEmpty ? words : kept
        return final.joined(separator: "-")
    }
}

/// Maps the club names found in match files and calendars to slugs in Teams.json.
struct TeamDirectory {
    private var strict: [String: String] = [:]
    private var loose: [String: String] = [:]
    private var bySlug: [String: TeamInfo] = [:]

    init(teams: [TeamInfo]) {
        for team in teams {
            bySlug[team.slug] = team
            for name in [team.matchFileName, team.name, team.shortName] {
                strict[TextFold.key(name)] = team.slug
            }
            if let classic = team.classicLongName { loose[TextFold.key(classic)] = team.slug }
            if let classic = team.classicName { loose[TextFold.key(classic)] = team.slug }
            for name in team.aliases + team.localNames + team.nicknames {
                let key = TextFold.key(name)
                if loose[key] == nil { loose[key] = team.slug }
            }
        }
    }

    func team(_ slug: String) -> TeamInfo? { bySlug[slug] }

    /// Exact name as written in the open match files (plus the club's formal names).
    func slug(forFileName name: String) -> String? {
        let key = TextFold.key(Self.stripCountry(name))
        if let hit = strict[key] { return hit }
        // The same club is sometimes written with or without its "FC" style affix.
        let affixes: Set<String> = ["fc", "cf", "afc"]
        let trimmed = key.split(separator: " ").map(String.init).filter { !affixes.contains($0) }.joined(separator: " ")
        for (candidate, slug) in strict {
            let other = candidate.split(separator: " ").map(String.init).filter { !affixes.contains($0) }.joined(separator: " ")
            if other == trimmed, !trimmed.isEmpty { return slug }
        }
        return nil
    }

    /// Looser lookup for calendars, where clubs write opponents informally ("Spurs", "Man Utd").
    func slug(forLooseName name: String) -> String? {
        if let hit = slug(forFileName: name) { return hit }
        return loose[TextFold.key(name)]
    }

    /// "Liverpool FC (ENG)" becomes "Liverpool FC".
    static func stripCountry(_ name: String) -> String {
        guard let open = name.lastIndex(of: "("), name.hasSuffix(")") else {
            return name.trimmingCharacters(in: .whitespaces)
        }
        let inside = name[name.index(after: open)..<name.index(before: name.endIndex)]
        if inside.count <= 3, inside.allSatisfy({ $0.isUppercase }) {
            return String(name[..<open]).trimmingCharacters(in: .whitespaces)
        }
        return name.trimmingCharacters(in: .whitespaces)
    }

    /// The three-letter country code in "Liverpool FC (ENG)", if present.
    static func countryCode(_ name: String) -> String? {
        guard let open = name.lastIndex(of: "("), name.hasSuffix(")") else { return nil }
        let inside = name[name.index(after: open)..<name.index(before: name.endIndex)]
        guard inside.count <= 3, inside.allSatisfy({ $0.isUppercase }) else { return nil }
        return String(inside)
    }
}

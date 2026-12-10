import Foundation

/// Spots headlines about a club's other sports. Several followed clubs (Real Madrid, Barcelona,
/// Bayern, Paris Saint-Germain, Monaco) also run basketball, handball or futsal teams under the same
/// name, and a news search on the club's name brings those stories back too. Pure and unit tested.
///
/// Only the headline is checked, on whole words, with accents and case ignored. Women's and youth
/// football are football and are kept.
enum OtherSportFilter {
    /// Words that mean another sport in every language the app reads.
    static let everywhere: [String] = [
        "basketball", "baloncesto", "basquet", "basquetbol", "basketbol", "pallacanestro", "basketballer", "basketballern",
        "euroleague", "euroliga", "eurolega", "euroligue", "eurocup", "nba", "acb", "liga endesa",
        "balonmano", "handbol", "asobal",
        "futsal", "futbol sala",
        "volleyball", "voleibol", "pallavolo",
        "hockey", "eishockey", "waterpolo", "water polo",
        "esports", "e sports"
    ]

    /// Words that mean another sport only outside English, where they are football terms
    /// ("handball" is an offence and a "volley" is a shot).
    static let byLanguage: [String: [String]] = [
        "es": ["basket", "handball"],
        "it": ["basket", "handball", "volley"],
        "de": ["basket", "handball", "handballer", "bbl"],
        "fr": ["basket", "handball", "hand", "volley"]
    ]

    static func isOtherSport(title: String, language: String) -> Bool {
        let text = " " + TextFold.key(title) + " "
        let terms = everywhere + (byLanguage[language] ?? [])
        return terms.contains { text.contains(" " + $0 + " ") }
    }
}

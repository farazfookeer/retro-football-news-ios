import Foundation

/// Decides whether an item is news, gossip or general league news. Pure and unit tested.
enum GossipClassifier {
    /// Rumour terms per language. English follows the brief's list, plus the obvious inflections.
    static let rumourTerms: [String: [String]] = [
        "en": ["linked", "eye", "eyes", "eyeing", "target", "targets", "bid", "bids", "talks", "interest", "interested",
               "swoop", "monitoring", "set to", "could sign", "approach", "rumour", "rumours", "gossip"],
        "es": ["interesa", "interes", "fichaje", "fichar", "oferta", "negocia", "negociaciones", "rumor", "rumores",
               "objetivo", "sondea", "pretende", "en la agenda", "podria fichar", "acercamiento", "mercado de fichajes"],
        "it": ["calciomercato", "mercato", "trattativa", "trattative", "offerta", "interesse", "obiettivo", "piace",
               "sondaggio", "nel mirino", "potrebbe firmare", "voci", "contatti"],
        "de": ["gerucht", "geruchte", "interesse", "angebot", "wechsel", "transfer", "im visier", "verhandlungen",
               "kandidat", "buhlt", "ablose", "konnte wechseln", "im gesprach"],
        "fr": ["mercato", "rumeur", "rumeurs", "piste", "offre", "interet", "cible", "negociations", "discussions",
               "transfert", "convoite", "dans le viseur", "pourrait signer", "approche"]
    ]

    static func isRumour(title: String, summary: String, language: String) -> Bool {
        let text = " " + TextFold.key(title + " " + summary) + " "
        let terms = rumourTerms[language] ?? rumourTerms["en"] ?? []
        return terms.contains { text.contains(" " + $0 + " ") }
    }

    /// - Parameters:
    ///   - feedScope: "team", "league" or "gossip".
    ///   - matchesFollowedTeam: whether the team matcher tied the item to at least one followed club.
    static func kind(title: String, summary: String, language: String, feedScope: String, matchesFollowedTeam: Bool) -> String {
        if feedScope == "gossip" { return NewsKind.gossip }
        if isRumour(title: title, summary: summary, language: language) { return NewsKind.gossip }
        if feedScope == "league", !matchesFollowedTeam { return NewsKind.league }
        return NewsKind.news
    }
}

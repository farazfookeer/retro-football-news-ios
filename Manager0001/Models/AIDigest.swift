import Foundation
import SwiftData

@Model
final class AIDigest {
    var id: UUID
    var teamSlug: String? // nil = "All clubs"
    var created: Date
    var provider: String
    var model: String
    var kind: String // "scout" or "briefing"
    var itemsJSON: String // [{headline, blurb, confidence, sourceLinks:[String]}]

    init(teamSlug: String?, created: Date, provider: String, model: String, kind: String, items: [ScoutItem]) {
        id = UUID()
        self.teamSlug = teamSlug
        self.created = created
        self.provider = provider
        self.model = model
        self.kind = kind
        let data = (try? JSONEncoder().encode(items)) ?? Data("[]".utf8)
        itemsJSON = String(data: data, encoding: .utf8) ?? "[]"
    }

    var items: [ScoutItem] {
        guard let data = itemsJSON.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([ScoutItem].self, from: data)) ?? []
    }
}

/// One validated AI-written gossip item. Every item cites at least one supplied link.
struct ScoutItem: Codable, Hashable, Identifiable {
    var headline: String
    var blurb: String
    var confidence: String // "Strong", "Mixed" or "Thin"
    var sourceLinks: [String]
    var teamSlug: String?

    var id: String { headline + "|" + sourceLinks.joined(separator: ",") }

    var confidenceValue: Confidence { Confidence(rawValue: confidence) ?? .thin }
}

enum DigestKind {
    static let scout = "scout"
    static let briefing = "briefing"
}

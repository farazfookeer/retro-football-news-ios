import Foundation

/// One news or gossip item handed to the AI. Only headline, short summary, source, link and date.
struct ScoutInput: Hashable {
    var title: String
    var summary: String
    var source: String
    var link: String
    var date: Date
    var alsoReportedBy: [String]

    var sources: Set<String> { Set([source] + alsoReportedBy) }
    var sourceCount: Int { sources.count }

    init(draft: NewsDraft) {
        title = draft.title
        summary = draft.summary
        source = draft.source
        link = draft.link
        date = draft.published
        alsoReportedBy = draft.alsoReportedBy
    }

    init(title: String, summary: String = "", source: String, link: String, date: Date = Date(), alsoReportedBy: [String] = []) {
        self.title = title
        self.summary = summary
        self.source = source
        self.link = link
        self.date = date
        self.alsoReportedBy = alsoReportedBy
    }
}

/// The grounding check every AI digest must pass. Unit tested.
enum ScoutValidator {
    /// Keeps only items that cite at least one supplied item (by link, or by the short ref the prompt
    /// gave it), cite nothing outside the input set, and whose
    /// confidence matches the number of independent sources behind the cited links.
    static func validate(json text: String, input: [ScoutInput], requireBlurb: Bool = true) -> [ScoutItem] {
        guard let raw = parse(text) else { return [] }
        let byLink = Dictionary(input.map { ($0.link, $0) }, uniquingKeysWith: { a, _ in a })
        // The prompt gives each item a short ref that stands for its link.
        var linkForRef: [String: String] = [:]
        for (index, item) in input.enumerated() {
            linkForRef[Prompts.ref(index).lowercased()] = item.link
        }
        var result: [ScoutItem] = []

        for entry in raw {
            let headline = tidy((entry["headline"] as? String) ?? "")
            let blurb = tidy((entry["blurb"] as? String) ?? "")
            let confidenceText = ((entry["confidence"] as? String) ?? "").trimmingCharacters(in: .whitespaces).capitalized
            let rawLinks = (entry["sourceLinks"] as? [Any]) ?? (entry["source_links"] as? [Any]) ?? (entry["links"] as? [Any]) ?? []
            let links = rawLinks
                .compactMap { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .map { cited in byLink[cited] != nil ? cited : (linkForRef[cited.lowercased()] ?? cited) }

            guard !headline.isEmpty, !(requireBlurb && blurb.isEmpty) else { continue }
            guard !links.isEmpty else { continue }
            guard links.allSatisfy({ byLink[$0] != nil }) else { continue }
            guard let confidence = Confidence(rawValue: confidenceText) else { continue }

            var sources: Set<String> = []
            for link in links {
                sources.formUnion(byLink[link]?.sources ?? [])
            }
            guard Confidence.forSourceCount(sources.count) == confidence else { continue }

            var unique: [String] = []
            for link in links where !unique.contains(link) { unique.append(link) }
            result.append(ScoutItem(headline: headline, blurb: blurb, confidence: confidence.rawValue, sourceLinks: unique, teamSlug: nil))
        }
        return result
    }

    /// Accepts `{"items":[...]}` or a bare array, with or without code fences around it.
    static func parse(_ text: String) -> [[String: Any]]? {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.hasPrefix("```") {
            body = body.split(separator: "\n", omittingEmptySubsequences: false).dropFirst().joined(separator: "\n")
            if let fence = body.range(of: "```", options: .backwards) {
                body = String(body[..<fence.lowerBound])
            }
        }
        if let start = body.firstIndex(where: { $0 == "{" || $0 == "[" }),
           let end = body.lastIndex(where: { $0 == "}" || $0 == "]" }), start < end {
            body = String(body[start...end])
        }
        guard let data = body.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) else {
            return nil
        }
        if let list = object as? [[String: Any]] { return list }
        if let dictionary = object as? [String: Any] {
            return (dictionary["items"] as? [[String: Any]]) ?? (dictionary["digest"] as? [[String: Any]])
        }
        return nil
    }

    /// The app never shows em-dashes, whatever the model wrote.
    static func tidy(_ text: String) -> String {
        text
            .replacingOccurrences(of: " \u{2014} ", with: ", ")
            .replacingOccurrences(of: "\u{2014}", with: ", ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct DigestOutcome {
    var items: [ScoutItem]
    var providerLabel: String
    var model: String
}

/// Builds the AI Scout Report: 3 to 6 short gossip items per followed club, grounded in fetched items.
@MainActor
struct ScoutReportService {
    nonisolated static let inputWindow: TimeInterval = 72 * 3600
    nonisolated static let maxItems = 12
    nonisolated static let summaryLimit = 160

    var engine: AIEngine
    /// Publishers whose terms do not allow their content in AI summaries.
    var excludedPublishers: Set<String> = []

    /// Gossip and news for one club from the last 72 hours, gossip first, newest first, at most 12.
    nonisolated static func input(for teamSlug: String, items: [NewsDraft], now: Date, excluded: Set<String> = []) -> [ScoutInput] {
        let cutoff = now.addingTimeInterval(-inputWindow)
        let relevant = items.filter {
            $0.teamSlugs.contains(teamSlug) && $0.published >= cutoff && $0.kind != NewsKind.league && !excluded.contains($0.source)
        }
        let sorted = relevant.sorted { a, b in
            if (a.kind == NewsKind.gossip) != (b.kind == NewsKind.gossip) { return a.kind == NewsKind.gossip }
            return a.published > b.published
        }
        return sorted.prefix(maxItems).map { ScoutInput(draft: $0) }
    }

    func report(team: TeamInfo, items: [NewsDraft], names: NameResolver, now: Date) async -> Result<DigestOutcome, AIError> {
        let input = Self.input(for: team.slug, items: items, now: now, excluded: excludedPublishers)
        guard !input.isEmpty else { return .failure(.validationFailed) }
        let result = await engine.run(
            system: Prompts.scoutSystem(club: names.name(team.slug, fallback: team.shortName), mapping: names.mapping),
            user: Prompts.digestUser(items: input, summaryLimit: Self.summaryLimit),
            maxTokens: 900,
            json: true
        ) { text -> [ScoutItem]? in
            let valid = ScoutValidator.validate(json: text, input: input)
            return valid.isEmpty ? nil : Array(valid.prefix(6))
        }
        switch result {
        case .success(let run):
            let tagged = run.value.map { item -> ScoutItem in
                var copy = item
                copy.teamSlug = team.slug
                return copy
            }
            return .success(DigestOutcome(items: tagged, providerLabel: run.providerLabel, model: run.model))
        case .failure(let error):
            return .failure(error)
        }
    }

    /// "All clubs" is the per-club reports merged: strongest first, at most six, no repeats.
    nonisolated static func merge(_ reports: [[ScoutItem]]) -> [ScoutItem] {
        var seen: Set<String> = []
        var all: [ScoutItem] = []
        let longest = reports.map { $0.count }.max() ?? 0
        // Take turns between clubs so one club cannot crowd out the rest.
        for index in 0..<longest {
            for report in reports where index < report.count {
                let item = report[index]
                let key = item.sourceLinks.sorted().joined(separator: "|")
                if seen.insert(key).inserted { all.append(item) }
            }
        }
        let ranked = all.enumerated().sorted { a, b in
            if a.element.confidenceValue.rank != b.element.confidenceValue.rank {
                return a.element.confidenceValue.rank > b.element.confidenceValue.rank
            }
            return a.offset < b.offset
        }
        return ranked.prefix(6).map { $0.element }
    }
}

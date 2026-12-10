import Foundation

/// Optional "Assistant Manager's briefing": five lines on the top stories since the last edition
/// for the active club, with the same grounding and validation rules as the Scout Report.
@MainActor
struct BriefingService {
    var engine: AIEngine
    var excludedPublishers: Set<String> = []

    nonisolated static func input(for teamSlug: String, items: [NewsDraft], since: Date, excluded: Set<String> = []) -> [ScoutInput] {
        let relevant = items.filter {
            $0.teamSlugs.contains(teamSlug) && $0.published >= since && !excluded.contains($0.source)
        }
        return relevant.sorted { $0.published > $1.published }.prefix(ScoutReportService.maxItems).map { ScoutInput(draft: $0) }
    }

    func briefing(team: TeamInfo, items: [NewsDraft], since: Date, names: NameResolver) async -> Result<DigestOutcome, AIError> {
        let input = Self.input(for: team.slug, items: items, since: since, excluded: excludedPublishers)
        guard !input.isEmpty else { return .failure(.validationFailed) }
        let result = await engine.run(
            system: Prompts.briefingSystem(club: names.name(team.slug, fallback: team.shortName), mapping: names.mapping),
            user: Prompts.digestUser(items: input, summaryLimit: ScoutReportService.summaryLimit),
            maxTokens: 600,
            json: true
        ) { text -> [ScoutItem]? in
            let valid = ScoutValidator.validate(json: text, input: input, requireBlurb: false)
            return valid.isEmpty ? nil : Array(valid.prefix(5))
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
}

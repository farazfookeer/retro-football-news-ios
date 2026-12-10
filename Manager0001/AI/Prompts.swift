import Foundation

/// Every instruction the app gives to an AI model lives here.
enum Prompts {
    static let noAIMessage = L("Turn on Apple Intelligence or add your own AI key in Settings to unlock the AI scout.")
    static let nothingSolid = L("The scout found nothing solid today")
    static let scoutFooter = L("AI-written from the sources listed. Rumours, not confirmed news.")
    static let privacyNote = L("On-device AI runs entirely on your iPhone. Cloud AI sends headlines and summaries to the provider you choose, using your own key.")

    static func nameRule(_ mapping: [String: String]) -> String {
        guard !mapping.isEmpty else { return "" }
        let pairs = mapping.keys.sorted().map { "\($0) = \(mapping[$0] ?? $0)" }.joined(separator: "; ")
        return " Refer to clubs by these display names: \(pairs)."
    }

    static func scoutSystem(club: String, mapping: [String: String]) -> String {
        """
        You are the scout at a football club, writing a short gossip report about \(club) in the flat, matter-of-fact tone of a football management game. \
        Write 3 to 6 short items. Use only facts found in the supplied items. Do not invent quotes, fees, players or clubs. \
        Every item must cite at least one supplied item by its ref (for example "S3"), copied exactly, in sourceLinks. \
        Each supplied item states how many sources carry it. Add up the sources behind the refs you cite: \
        confidence is "Strong" for 3 or more independent sources, "Mixed" for 2 and "Thin" for 1. \
        Write in \(AppLanguage.nameForAI). Do not use em-dashes.\(nameRule(mapping)) \
        Output structured data only: a JSON object {"items":[{"headline":"...","blurb":"...","confidence":"Strong|Mixed|Thin","sourceLinks":["S1"]}]}.
        """
    }

    static func briefingSystem(club: String, mapping: [String: String]) -> String {
        """
        You are the assistant manager at \(club), giving the manager a five-line briefing on the top stories since the last edition, in the flat, matter-of-fact tone of a football management game. \
        Write exactly 5 items. Each headline is one plain sentence. Leave each blurb empty. Use only facts found in the supplied items. \
        Do not invent quotes, fees, players or clubs. Every item must cite at least one supplied item by its ref (for example "S3"), copied exactly, in sourceLinks. \
        Each supplied item states how many sources carry it. Add up the sources behind the refs you cite: \
        confidence is "Strong" for 3 or more independent sources, "Mixed" for 2 and "Thin" for 1. \
        Write in \(AppLanguage.nameForAI). Do not use em-dashes.\(nameRule(mapping)) \
        Output structured data only: a JSON object {"items":[{"headline":"...","blurb":"","confidence":"Strong|Mixed|Thin","sourceLinks":["S1"]}]}.
        """
    }

    /// Lists the supplied items. Each gets a short ref ("S1", "S2", ...) that stands for its link:
    /// article links can run to hundreds of characters, which the small on-device context window
    /// cannot afford and which models tend to mangle. Refs are turned back into links on validation.
    static func digestUser(items: [ScoutInput], summaryLimit: Int) -> String {
        var lines: [String] = ["Supplied items:"]
        for (index, item) in items.enumerated() {
            var summary = item.summary
            if summary.count > summaryLimit { summary = String(summary.prefix(summaryLimit)) }
            var line = "ref: \(ref(index)) | \(item.title) | source: \(item.source) | sources: \(item.sourceCount)"
            if !item.alsoReportedBy.isEmpty {
                line += " | also reported by: \(item.alsoReportedBy.joined(separator: ", "))"
            }
            if !summary.isEmpty { line += " | summary: \(summary)" }
            lines.append(line)
        }
        return lines.joined(separator: "\n")
    }

    static func ref(_ index: Int) -> String { "S\(index + 1)" }

    static var translateSystem: String {
        "Translate the football headline into \(AppLanguage.nameForAI). Reply with the translated headline only, on one line, with no quotation marks and no em-dashes."
    }

    static func translateUser(title: String, language: String) -> String {
        "Language code: \(language)\nHeadline: \(title)"
    }
}

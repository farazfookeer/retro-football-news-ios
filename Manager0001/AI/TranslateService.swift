import Foundation

/// On-demand headline translation for non-English items (the "Translate" button in the reader).
@MainActor
struct TranslateService {
    var engine: AIEngine

    func translate(title: String, language: String) async -> Result<AIRunResult<String>, AIError> {
        await engine.run(
            system: Prompts.translateSystem,
            user: Prompts.translateUser(title: title, language: language),
            maxTokens: 120,
            json: false
        ) { text -> String? in
            let line = ScoutValidator.tidy(text.split(separator: "\n").first.map(String.init) ?? "")
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”' "))
            return line.isEmpty ? nil : line
        }
    }
}

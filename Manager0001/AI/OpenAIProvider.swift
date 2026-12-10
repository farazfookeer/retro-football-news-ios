import Foundation

/// OpenAI Responses API with the user's own key.
/// Checked against OpenAI's documentation on 2026-12-10: `POST https://api.openai.com/v1/responses`
/// is the recommended endpoint; `instructions` carries the system text, `input` the user text,
/// `max_output_tokens` includes reasoning tokens and JSON mode is `text.format.type = json_object`.
struct OpenAIProvider: AIProvider {
    var apiKey: String
    var model: String
    var transport: AITransport

    static let endpoint = URL(string: "https://api.openai.com/v1/responses")!

    func payload(system: String, user: String, maxTokens: Int, json: Bool) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "instructions": json ? system + "\nReply with a JSON object only." : system,
            "input": user,
            "max_output_tokens": max(maxTokens * 4, 2048),
            "store": false
        ]
        if model.hasPrefix("gpt-6") || model.hasPrefix("gpt-5") {
            body["reasoning"] = ["effort": "low"]
        }
        if json {
            body["text"] = ["format": ["type": "json_object"]]
        }
        return body
    }

    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String {
        let response = try await CloudHTTP.send(
            transport: transport,
            url: Self.endpoint,
            headers: ["Authorization": "Bearer \(apiKey)"],
            payload: payload(system: system, user: user, maxTokens: maxTokens, json: json),
            provider: "OpenAI"
        )
        // The text is not guaranteed to be the first output item, so walk the list.
        var text = ""
        for item in (response["output"] as? [[String: Any]]) ?? [] where (item["type"] as? String) == "message" {
            for part in (item["content"] as? [[String: Any]]) ?? [] {
                if (part["type"] as? String) == "output_text", let piece = part["text"] as? String {
                    text += piece
                }
                if (part["type"] as? String) == "refusal" {
                    throw AIError.refused
                }
            }
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIError.badResponse("OpenAI sent an empty answer. Try again.")
        }
        return text
    }
}

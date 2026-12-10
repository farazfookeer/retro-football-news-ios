import Foundation

/// Google Gemini with the user's own key.
/// Checked against Google's documentation on 2026-12-10. This uses `generateContent`, which Google
/// now calls legacy but documents as fully supported; the newer Interactions API is recommended for
/// new work and would be the endpoint to move to later. Sampling settings are not sent because
/// current models ignore them and will reject them in a future release.
struct GeminiProvider: AIProvider {
    var apiKey: String
    var model: String
    var transport: AITransport

    static func endpoint(model: String) -> URL? {
        let safe = model.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? model
        return URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(safe):generateContent")
    }

    func payload(system: String, user: String, maxTokens: Int, json: Bool) -> [String: Any] {
        var config: [String: Any] = ["maxOutputTokens": max(maxTokens * 4, 2048)]
        if json {
            config["responseMimeType"] = "application/json"
        }
        return [
            "system_instruction": ["parts": [["text": system]]],
            "contents": [["role": "user", "parts": [["text": user]]]],
            "generationConfig": config
        ]
    }

    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String {
        guard let url = Self.endpoint(model: model) else {
            throw AIError.notConfigured("Enter a Gemini model name in Settings.")
        }
        // The key travels in a header, never in the URL.
        let response = try await CloudHTTP.send(
            transport: transport,
            url: url,
            headers: ["x-goog-api-key": apiKey],
            payload: payload(system: system, user: user, maxTokens: maxTokens, json: json),
            provider: "Gemini"
        )
        let candidates = (response["candidates"] as? [[String: Any]]) ?? []
        if let reason = candidates.first?["finishReason"] as? String, reason == "SAFETY" || reason == "PROHIBITED_CONTENT" {
            throw AIError.refused
        }
        let content = candidates.first?["content"] as? [String: Any]
        let parts = (content?["parts"] as? [[String: Any]]) ?? []
        let text = parts.compactMap { $0["text"] as? String }.joined()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIError.badResponse("Gemini sent an empty answer. Try again.")
        }
        return text
    }
}

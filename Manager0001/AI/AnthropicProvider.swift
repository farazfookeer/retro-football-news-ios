import Foundation

/// Anthropic Messages API over raw HTTPS with the user's own key.
/// Checked against the Claude API documentation on 2026-12-10:
///  - `POST https://api.anthropic.com/v1/messages`, headers `x-api-key` and `anthropic-version: 2026-10-21`.
///  - Under that version `temperature`, `top_p` and `top_k` are rejected, so none is sent.
///  - Thinking is on by default on Claude 5 models and counts towards `max_tokens`, so the cap is
///    generous and effort is set to low for these short digests.
///  - A response can stop with `stop_reason: "refusal"`; the newest models accept server-side
///    fallbacks, which are requested so a declined request is retried on another model in the same call.
struct AnthropicProvider: AIProvider {
    var apiKey: String
    var model: String
    var transport: AITransport

    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2026-10-21"
    static let fallbackBeta = "server-side-fallback-2026-07-01"

    static func supportsFallbacks(_ model: String) -> Bool {
        ["claude-fable-5-2", "claude-fable-5-1", "claude-opus-5", "claude-sonnet-5-5"].contains { model.hasPrefix($0) }
    }

    static func supportsEffort(_ model: String) -> Bool {
        !(model.contains("haiku-4-5") || model.contains("sonnet-4-5") || model.contains("-3-"))
    }

    func payload(system: String, user: String, maxTokens: Int, json: Bool) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "max_tokens": max(maxTokens * 4, 4096),
            "system": json ? system + "\nReply with JSON only, no code fences and no commentary." : system,
            "messages": [["role": "user", "content": user]]
        ]
        if Self.supportsEffort(model) {
            body["output_config"] = ["effort": "low"]
        }
        if Self.supportsFallbacks(model) {
            body["fallbacks"] = "default"
        }
        return body
    }

    func headers() -> [String: String] {
        var headers = ["x-api-key": apiKey, "anthropic-version": Self.apiVersion]
        if Self.supportsFallbacks(model) {
            headers["anthropic-beta"] = Self.fallbackBeta
        }
        return headers
    }

    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String {
        let response = try await CloudHTTP.send(
            transport: transport,
            url: Self.endpoint,
            headers: headers(),
            payload: payload(system: system, user: user, maxTokens: maxTokens, json: json),
            provider: "Anthropic"
        )
        if (response["stop_reason"] as? String) == "refusal" {
            throw AIError.refused
        }
        let blocks = (response["content"] as? [[String: Any]]) ?? []
        // A thinking block can come first, so every text block is collected rather than reading content[0].
        let text = blocks.filter { ($0["type"] as? String) == "text" }.compactMap { $0["text"] as? String }.joined()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIError.badResponse("Anthropic sent an empty answer. Try again.")
        }
        return text
    }
}

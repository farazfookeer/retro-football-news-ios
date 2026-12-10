import Foundation

/// Any endpoint that speaks the OpenAI Chat Completions format at a custom base URL
/// (for example a local model server). The key is optional for servers that do not need one.
struct OpenAICompatibleProvider: AIProvider {
    var apiKey: String
    var model: String
    var baseURL: String
    var transport: AITransport

    static func endpoint(baseURL: String) -> URL? {
        var base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else { return nil }
        while base.hasSuffix("/") { base.removeLast() }
        if base.hasSuffix("/chat/completions") { return URL(string: base) }
        return URL(string: base + "/chat/completions")
    }

    func payload(system: String, user: String, maxTokens: Int, json: Bool) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": json ? system + "\nReply with a JSON object only." : system],
                ["role": "user", "content": user]
            ],
            "max_tokens": max(maxTokens, 256)
        ]
        if json {
            body["response_format"] = ["type": "json_object"]
        }
        return body
    }

    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String {
        guard let url = Self.endpoint(baseURL: baseURL) else {
            throw AIError.notConfigured(L("Enter the base URL of your OpenAI-compatible endpoint in Settings."))
        }
        guard !model.isEmpty else {
            throw AIError.notConfigured(L("Enter a model name for your OpenAI-compatible endpoint in Settings."))
        }
        var headers: [String: String] = [:]
        if !apiKey.isEmpty { headers["Authorization"] = "Bearer \(apiKey)" }
        let response = try await CloudHTTP.send(
            transport: transport,
            url: url,
            headers: headers,
            payload: payload(system: system, user: user, maxTokens: maxTokens, json: json),
            provider: L("Your endpoint")
        )
        let choices = (response["choices"] as? [[String: Any]]) ?? []
        let message = choices.first?["message"] as? [String: Any]
        let text = (message?["content"] as? String) ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIError.badResponse(CloudHTTP.emptyAnswer(L("Your endpoint")))
        }
        return text
    }
}

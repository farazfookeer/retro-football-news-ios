import Foundation

enum AIProviderKind: String, CaseIterable, Codable {
    case appleOnDevice, anthropic, openai, gemini, openAICompatible

    var displayName: String {
        switch self {
        case .appleOnDevice: return L("on-device")
        case .anthropic: return "Anthropic"
        case .openai: return "OpenAI"
        case .gemini: return "Gemini"
        case .openAICompatible: return L("Custom")
        }
    }

    var settingsName: String {
        switch self {
        case .appleOnDevice: return L("Apple on-device")
        case .anthropic: return "Anthropic (Claude)"
        case .openai: return "OpenAI"
        case .gemini: return "Google Gemini"
        case .openAICompatible: return L("OpenAI-compatible endpoint")
        }
    }

    /// Default model names, looked up in each provider's documentation on 2026-12-10.
    var defaultModel: String {
        switch self {
        case .appleOnDevice: return "Apple Intelligence"
        case .anthropic: return "claude-opus-5-5"
        case .openai: return "gpt-6-luna"
        case .gemini: return "gemini-3.5-flash-lite"
        case .openAICompatible: return ""
        }
    }

    static var cloud: [AIProviderKind] { [.anthropic, .openai, .gemini, .openAICompatible] }

    var keychainAccount: String { "ai-key-\(rawValue)" }
}

protocol AIProvider {
    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String
}

/// Everything that can go wrong with an AI call, with a plain-words message for each.
enum AIError: Error, Equatable {
    case noProvider
    case keyRejected(String)
    case rateLimited(String)
    case providerBusy(String)
    case billing(String)
    case network
    case badResponse(String)
    case refused
    case capReached(Int)
    case validationFailed
    case unavailable(String)
    case notConfigured(String)

    var plainMessage: String {
        switch self {
        case .noProvider:
            return Prompts.noAIMessage
        case .keyRejected(let provider):
            return L("Your key was rejected by \(provider).")
        case .rateLimited(let provider):
            return L("\(provider) says you have sent too many requests. Try again later.")
        case .providerBusy(let provider):
            return L("\(provider) is busy or having problems. Try again later.")
        case .billing(let provider):
            return L("\(provider) reports a billing problem with your account.")
        case .network:
            return L("The AI provider could not be reached. Check your connection.")
        case .badResponse(let detail):
            return detail.isEmpty ? L("The AI provider sent an answer the app could not read.") : detail
        case .refused:
            return L("The AI declined to write this.")
        case .capReached(let cap):
            return L("Daily limit of \(cap) cloud AI calls reached. It resets tomorrow, or change it in Settings.")
        case .validationFailed:
            return L("The scout found nothing solid today.")
        case .unavailable(let message):
            return message
        case .notConfigured(let detail):
            return detail
        }
    }
}

/// Minimal POST abstraction so cloud providers can be tested with mocks. No real key is ever used in tests.
protocol AITransport: Sendable {
    func post(url: URL, headers: [String: String], body: Data, timeout: TimeInterval) async throws -> (status: Int, data: Data)
}

struct URLSessionAITransport: AITransport {
    func post(url: URL, headers: [String: String], body: Data, timeout: TimeInterval) async throws -> (status: Int, data: Data) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
    }
}

/// Shared helpers for the cloud providers.
enum CloudHTTP {
    static func send(
        transport: AITransport, url: URL, headers: [String: String], payload: [String: Any], provider: String, timeout: TimeInterval = 90
    ) async throws -> [String: Any] {
        let body = try JSONSerialization.data(withJSONObject: payload)
        let status: Int
        let data: Data
        do {
            (status, data) = try await transport.post(url: url, headers: headers, body: body, timeout: timeout)
        } catch {
            throw AIError.network
        }
        var object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        if object == nil, let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] {
            object = list.first
        }
        guard (200..<300).contains(status) else {
            throw error(status: status, body: object, provider: provider)
        }
        guard let object else { throw AIError.badResponse("") }
        return object
    }

    static func emptyAnswer(_ provider: String) -> String {
        L("\(provider) sent an empty answer. Try again.")
    }

    /// Maps HTTP failures to plain-words errors. The key itself is never included in a message.
    static func error(status: Int, body: [String: Any]?, provider: String) -> AIError {
        let detail = body?["error"] as? [String: Any]
        let type = (detail?["type"] as? String) ?? (detail?["status"] as? String) ?? ""
        let code = (detail?["code"] as? String) ?? ""
        let message = ((detail?["message"] as? String) ?? "").lowercased()
        let keyProblem = status == 401 || status == 403
            || type == "authentication_error" || type == "permission_error"
            || code == "invalid_api_key" || message.contains("api key not valid") || message.contains("incorrect api key")
        if keyProblem { return .keyRejected(provider) }
        if status == 402 || type == "billing_error" || code == "insufficient_quota" { return .billing(provider) }
        if status == 429 { return .rateLimited(provider) }
        if status >= 500 { return .providerBusy(provider) }
        if status == 404 { return .badResponse(L("\(provider) did not recognise the model name. Check it in Settings.")) }
        return .badResponse(L("\(provider) rejected the request (\(status)). Check the model name in Settings."))
    }
}

import Foundation

/// How the user wants AI to be chosen. "Auto" is the default.
enum AIMode: Equatable, Hashable {
    case auto
    case onDeviceOnly
    case cloud(AIProviderKind)

    var storageValue: String {
        switch self {
        case .auto: return "auto"
        case .onDeviceOnly: return "onDevice"
        case .cloud(let kind): return kind.rawValue
        }
    }

    init(storageValue: String) {
        switch storageValue {
        case "auto": self = .auto
        case "onDevice": self = .onDeviceOnly
        default:
            if let kind = AIProviderKind(rawValue: storageValue), kind != .appleOnDevice {
                self = .cloud(kind)
            } else {
                self = .auto
            }
        }
    }

    var displayName: String {
        switch self {
        case .auto: return L("Auto")
        case .onDeviceOnly: return L("On-device only")
        case .cloud(let kind): return kind.settingsName
        }
    }
}

enum AIRoute: Equatable {
    case onDevice
    case cloud(AIProviderKind)
    case none
}

/// The user's AI choices, as plain values.
struct AISettings: Equatable {
    var mode: AIMode = .auto
    var models: [AIProviderKind: String] = [:]
    var compatibleBaseURL: String = ""
    var dailyCap: Int = AIUsageMeter.defaultDailyCap
    /// The cloud provider "Auto" prefers when on-device AI is not available.
    var preferredCloud: AIProviderKind = .anthropic

    func model(for kind: AIProviderKind) -> String {
        let chosen = (models[kind] ?? "").trimmingCharacters(in: .whitespaces)
        return chosen.isEmpty ? kind.defaultModel : chosen
    }
}

/// Pure routing rules, unit tested with mocked availability states.
enum AIRouter {
    /// "Auto" uses on-device when available, otherwise the user's own key, otherwise nothing.
    static func route(mode: AIMode, availability: AIAvailabilityState, keyed: Set<AIProviderKind>, preferredCloud: AIProviderKind) -> AIRoute {
        switch mode {
        case .auto:
            if availability == .available { return .onDevice }
            if let kind = cloudChoice(keyed: keyed, preferred: preferredCloud) { return .cloud(kind) }
            return .none
        case .onDeviceOnly:
            return availability == .available ? .onDevice : .none
        case .cloud(let kind):
            return keyed.contains(kind) ? .cloud(kind) : .none
        }
    }

    /// Where an on-device run may retry in the cloud: only in Auto mode, and only if a key is set.
    static func fallback(mode: AIMode, keyed: Set<AIProviderKind>, preferredCloud: AIProviderKind) -> AIProviderKind? {
        guard mode == .auto else { return nil }
        return cloudChoice(keyed: keyed, preferred: preferredCloud)
    }

    static func cloudChoice(keyed: Set<AIProviderKind>, preferred: AIProviderKind) -> AIProviderKind? {
        if keyed.contains(preferred) { return preferred }
        return AIProviderKind.cloud.first { keyed.contains($0) }
    }
}

struct AIRunResult<Value> {
    var value: Value
    var providerLabel: String // "on-device" or the cloud provider's name, shown on the AIBadge
    var model: String
}

/// Runs AI requests: picks the provider, applies the daily cap, retries and falls back.
@MainActor
final class AIEngine {
    var settings: () -> AISettings
    var availability: () -> AIAvailabilityState
    let secrets: SecretStore
    let meter: AIUsageMeter
    let transport: AITransport
    var onDeviceProvider: () -> AIProvider?
    /// Lets tests swap in mock cloud providers. Nil uses the real ones.
    var cloudProviderOverride: ((AIProviderKind) -> AIProvider?)?

    init(
        settings: @escaping () -> AISettings,
        availability: @escaping () -> AIAvailabilityState = AIAvailability.current,
        secrets: SecretStore = Keychain.shared,
        meter: AIUsageMeter = AIUsageMeter(),
        transport: AITransport = URLSessionAITransport(),
        onDeviceProvider: @escaping () -> AIProvider? = OnDeviceProviderFactory.make
    ) {
        self.settings = settings
        self.availability = availability
        self.secrets = secrets
        self.meter = meter
        self.transport = transport
        self.onDeviceProvider = onDeviceProvider
    }

    /// Providers that can be used: those with a key in the Keychain, plus a custom endpoint with a base URL.
    var keyedProviders: Set<AIProviderKind> {
        var keyed: Set<AIProviderKind> = []
        for kind in [AIProviderKind.anthropic, .openai, .gemini] where !(secrets.secret(for: kind.keychainAccount) ?? "").isEmpty {
            keyed.insert(kind)
        }
        if !settings().compatibleBaseURL.trimmingCharacters(in: .whitespaces).isEmpty {
            keyed.insert(.openAICompatible)
        }
        return keyed
    }

    var currentRoute: AIRoute {
        let current = settings()
        return AIRouter.route(mode: current.mode, availability: availability(), keyed: keyedProviders, preferredCloud: current.preferredCloud)
    }

    var isAvailable: Bool { currentRoute != .none }

    func cloudProvider(_ kind: AIProviderKind) -> AIProvider? {
        if let override = cloudProviderOverride { return override(kind) }
        let current = settings()
        let key = secrets.secret(for: kind.keychainAccount) ?? ""
        let model = current.model(for: kind)
        switch kind {
        case .anthropic: return AnthropicProvider(apiKey: key, model: model, transport: transport)
        case .openai: return OpenAIProvider(apiKey: key, model: model, transport: transport)
        case .gemini: return GeminiProvider(apiKey: key, model: model, transport: transport)
        case .openAICompatible: return OpenAICompatibleProvider(apiKey: key, model: model, baseURL: current.compatibleBaseURL, transport: transport)
        case .appleOnDevice: return nil
        }
    }

    /// Runs one request and validates the answer.
    /// - On-device: up to two attempts. In Auto mode, if both fail validation or the model's
    ///   guardrails refuse, and a key is set, the request is retried once in the cloud.
    /// - Cloud: one attempt, counted against the daily cap. On-device runs are never counted.
    func run<Value>(
        system: String,
        user: String,
        maxTokens: Int,
        json: Bool,
        validate: (String) -> Value?
    ) async -> Result<AIRunResult<Value>, AIError> {
        let current = settings()
        let keyed = keyedProviders
        let route = AIRouter.route(mode: current.mode, availability: availability(), keyed: keyed, preferredCloud: current.preferredCloud)

        switch route {
        case .none:
            return .failure(.noProvider)
        case .cloud(let kind):
            return await runCloud(kind, system: system, user: user, maxTokens: maxTokens, json: json, validate: validate)
        case .onDevice:
            guard let provider = onDeviceProvider() else { return .failure(.noProvider) }
            var lastError: AIError = .validationFailed
            for _ in 0..<2 {
                do {
                    let text = try await provider.complete(system: system, user: user, maxTokens: maxTokens, json: json)
                    if let value = validate(text) {
                        return .success(AIRunResult(value: value, providerLabel: AIProviderKind.appleOnDevice.displayName, model: AIProviderKind.appleOnDevice.defaultModel))
                    }
                    lastError = .validationFailed
                } catch let error as AIError {
                    lastError = error
                    if error == .refused { break }
                } catch {
                    lastError = .badResponse("")
                }
            }
            if let kind = AIRouter.fallback(mode: current.mode, keyed: keyed, preferredCloud: current.preferredCloud) {
                return await runCloud(kind, system: system, user: user, maxTokens: maxTokens, json: json, validate: validate)
            }
            return .failure(lastError)
        }
    }

    private func runCloud<Value>(
        _ kind: AIProviderKind, system: String, user: String, maxTokens: Int, json: Bool, validate: (String) -> Value?
    ) async -> Result<AIRunResult<Value>, AIError> {
        let current = settings()
        guard meter.canCall(cap: current.dailyCap) else { return .failure(.capReached(current.dailyCap)) }
        guard let provider = cloudProvider(kind) else { return .failure(.noProvider) }
        do {
            let text = try await provider.complete(system: system, user: user, maxTokens: maxTokens, json: json)
            meter.record(promptCharacters: system.count + user.count, responseCharacters: text.count)
            guard let value = validate(text) else { return .failure(.validationFailed) }
            return .success(AIRunResult(value: value, providerLabel: kind.displayName, model: current.model(for: kind)))
        } catch let error as AIError {
            return .failure(error)
        } catch {
            return .failure(.network)
        }
    }

    /// "Test connection" for a cloud provider. One small request, counted like any other.
    func testConnection(_ kind: AIProviderKind) async -> Result<String, AIError> {
        guard let provider = cloudProvider(kind) else { return .failure(.noProvider) }
        do {
            let text = try await provider.complete(system: "You are a connection test. Reply with the single word OK.", user: "Connection test.", maxTokens: 16, json: false)
            meter.record(promptCharacters: 80, responseCharacters: text.count)
            let name = kind.displayName
            return .success(L("Connection to \(name) works."))
        } catch let error as AIError {
            return .failure(error)
        } catch {
            return .failure(.network)
        }
    }
}

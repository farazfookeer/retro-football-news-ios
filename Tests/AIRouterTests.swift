import Foundation
import Testing
@testable import Manager0001

@Suite struct AIRouterTests {
    private let allStates: [AIAvailabilityState] = [.available, .deviceNotEligible, .appleIntelligenceOff, .modelNotReady]

    @Test func autoPrefersOnDeviceThenOwnKeyThenNothing() {
        #expect(AIRouter.route(mode: .auto, availability: .available, keyed: [.openai], preferredCloud: .anthropic) == .onDevice)
        #expect(AIRouter.route(mode: .auto, availability: .available, keyed: [], preferredCloud: .anthropic) == .onDevice)
        for state in allStates where state != .available {
            #expect(AIRouter.route(mode: .auto, availability: state, keyed: [.openai], preferredCloud: .anthropic) == .cloud(.openai))
            #expect(AIRouter.route(mode: .auto, availability: state, keyed: [], preferredCloud: .anthropic) == .none)
        }
        // With several keys the preferred provider is used.
        #expect(AIRouter.route(mode: .auto, availability: .deviceNotEligible, keyed: [.openai, .gemini], preferredCloud: .gemini) == .cloud(.gemini))
        #expect(AIRouter.route(mode: .auto, availability: .modelNotReady, keyed: [.openai, .gemini], preferredCloud: .anthropic) == .cloud(.openai))
    }

    @Test func onDeviceOnlyNeverUsesTheCloud() {
        #expect(AIRouter.route(mode: .onDeviceOnly, availability: .available, keyed: [.anthropic], preferredCloud: .anthropic) == .onDevice)
        for state in allStates where state != .available {
            #expect(AIRouter.route(mode: .onDeviceOnly, availability: state, keyed: [.anthropic], preferredCloud: .anthropic) == .none)
        }
        #expect(AIRouter.fallback(mode: .onDeviceOnly, keyed: [.anthropic], preferredCloud: .anthropic) == nil)
    }

    @Test func aChosenCloudProviderNeedsItsKey() {
        #expect(AIRouter.route(mode: .cloud(.gemini), availability: .available, keyed: [.gemini], preferredCloud: .anthropic) == .cloud(.gemini))
        #expect(AIRouter.route(mode: .cloud(.gemini), availability: .available, keyed: [.openai], preferredCloud: .anthropic) == .none)
        #expect(AIRouter.fallback(mode: .cloud(.gemini), keyed: [.gemini], preferredCloud: .anthropic) == nil)
    }

    @Test func fallbackOnlyExistsInAutoWithAKey() {
        #expect(AIRouter.fallback(mode: .auto, keyed: [.anthropic], preferredCloud: .anthropic) == .anthropic)
        #expect(AIRouter.fallback(mode: .auto, keyed: [], preferredCloud: .anthropic) == nil)
    }

    @Test func availabilityMessagesArePlainWords() {
        #expect(AIAvailabilityState.available.message == "On-device AI ready")
        #expect(AIAvailabilityState.deviceNotEligible.message == "This iPhone doesn't support Apple Intelligence")
        #expect(AIAvailabilityState.appleIntelligenceOff.message == "Turn on Apple Intelligence in Settings to use on-device AI")
        #expect(AIAvailabilityState.modelNotReady.message == "Apple's model is still downloading. Try again later.")
    }

    @Test func modeSurvivesStorage() {
        for mode in [AIMode.auto, .onDeviceOnly, .cloud(.anthropic), .cloud(.openAICompatible)] {
            #expect(AIMode(storageValue: mode.storageValue) == mode)
        }
        #expect(AIMode(storageValue: "nonsense") == .auto)
        #expect(AIMode(storageValue: AIProviderKind.appleOnDevice.rawValue) == .auto)
    }

    // MARK: Engine behaviour with mocked providers

    @MainActor
    private func engine(
        mode: AIMode, availability: AIAvailabilityState, onDevice: MockAIProvider?, cloud: MockAIProvider?,
        key: Bool, cap: Int = 60
    ) -> (AIEngine, AIUsageMeter) {
        let secrets = InMemorySecretStore()
        if key { secrets.setSecret("test-key-not-real", for: AIProviderKind.anthropic.keychainAccount) }
        let meter = AIUsageMeter(defaults: .scratch())
        let settings = AISettings(mode: mode, dailyCap: cap, preferredCloud: .anthropic)
        let engine = AIEngine(
            settings: { settings }, availability: { availability }, secrets: secrets, meter: meter,
            transport: MockAITransport(status: 500, body: "{}"), onDeviceProvider: { onDevice }
        )
        engine.cloudProviderOverride = { _ in cloud }
        return (engine, meter)
    }

    private func accept(_ text: String) -> String? { text == "good" ? text : nil }

    @MainActor @Test func onDeviceRunIsUsedAndNeverCounted() async {
        let device = MockAIProvider([.success("good")])
        let cloud = MockAIProvider([.success("good")])
        let (engine, meter) = engine(mode: .auto, availability: .available, onDevice: device, cloud: cloud, key: true)
        let result = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        guard case .success(let run) = result else {
            Issue.record("Expected success")
            return
        }
        #expect(run.providerLabel == "on-device")
        #expect(device.calls == 1)
        #expect(cloud.calls == 0)
        #expect(meter.requestsThisMonth == 0)
        #expect(meter.callsToday == 0)
    }

    @MainActor @Test func twoFailedValidationsFallBackToTheCloudOnce() async {
        let device = MockAIProvider([.success("bad"), .success("bad")])
        let cloud = MockAIProvider([.success("good")])
        let (engine, meter) = engine(mode: .auto, availability: .available, onDevice: device, cloud: cloud, key: true)
        let result = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        guard case .success(let run) = result else {
            Issue.record("Expected success")
            return
        }
        #expect(device.calls == 2)
        #expect(cloud.calls == 1)
        #expect(run.providerLabel == "Anthropic")
        #expect(meter.requestsThisMonth == 1)
    }

    @MainActor @Test func aSecondOnDeviceAttemptCanSucceed() async {
        let device = MockAIProvider([.success("bad"), .success("good")])
        let cloud = MockAIProvider([.success("good")])
        let (engine, _) = engine(mode: .auto, availability: .available, onDevice: device, cloud: cloud, key: true)
        let result = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        guard case .success(let run) = result else {
            Issue.record("Expected success")
            return
        }
        #expect(run.providerLabel == "on-device")
        #expect(device.calls == 2)
        #expect(cloud.calls == 0)
    }

    @MainActor @Test func aGuardrailRefusalGoesStraightToTheCloud() async {
        let device = MockAIProvider([.failure(.refused)])
        let cloud = MockAIProvider([.success("good")])
        let (engine, _) = engine(mode: .auto, availability: .available, onDevice: device, cloud: cloud, key: true)
        let result = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        #expect(device.calls == 1)
        #expect(cloud.calls == 1)
        if case .failure = result { Issue.record("Expected success") }
    }

    @MainActor @Test func withoutAKeyOrOutsideAutoThereIsNoFallback() async {
        let device = MockAIProvider([.success("bad")])
        let cloud = MockAIProvider([.success("good")])
        let (noKey, _) = engine(mode: .auto, availability: .available, onDevice: device, cloud: cloud, key: false)
        let first = await noKey.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        #expect(cloud.calls == 0)
        if case .failure(let error) = first { #expect(error == .validationFailed) } else { Issue.record("Expected failure") }

        let (deviceOnly, _) = engine(mode: .onDeviceOnly, availability: .available, onDevice: MockAIProvider([.success("bad")]), cloud: cloud, key: true)
        let second = await deviceOnly.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        #expect(cloud.calls == 0)
        if case .success = second { Issue.record("Expected failure") }
    }

    @MainActor @Test func noModelAndNoKeyGivesTheEmptyState() async {
        let (engine, _) = engine(mode: .auto, availability: .deviceNotEligible, onDevice: nil, cloud: nil, key: false)
        #expect(!engine.isAvailable)
        let result = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        if case .failure(let error) = result {
            #expect(error == .noProvider)
            #expect(error.plainMessage == "Turn on Apple Intelligence or add your own AI key in Settings to unlock the AI scout.")
        } else {
            Issue.record("Expected failure")
        }
    }

    @MainActor @Test func theDailyCapStopsCloudCalls() async {
        let cloud = MockAIProvider([.success("good")])
        let (engine, meter) = engine(mode: .auto, availability: .deviceNotEligible, onDevice: nil, cloud: cloud, key: true, cap: 2)
        for _ in 0..<2 {
            _ = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        }
        #expect(meter.callsToday == 2)
        let third = await engine.run(system: "s", user: "u", maxTokens: 10, json: false, validate: accept)
        #expect(cloud.calls == 2)
        if case .failure(let error) = third { #expect(error == .capReached(2)) } else { Issue.record("Expected the cap") }
    }

    // MARK: Cloud providers against a mock transport

    @Test func anthropicRequestShapeAndAnswer() async throws {
        let captured = Captured()
        let transport = MockAITransport(
            status: 200,
            body: "{\"content\":[{\"type\":\"thinking\",\"thinking\":\"\"},{\"type\":\"text\",\"text\":\"Hello\"}],\"stop_reason\":\"end_turn\",\"usage\":{\"input_tokens\":5,\"output_tokens\":2}}",
            capture: { url, headers, body in captured.set(url, headers, body) }
        )
        let provider = AnthropicProvider(apiKey: "test-key-not-real", model: "claude-opus-5-5", transport: transport)
        let text = try await provider.complete(system: "System", user: "User", maxTokens: 100, json: true)
        #expect(text == "Hello")
        #expect(captured.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(captured.headers["x-api-key"] == "test-key-not-real")
        #expect(captured.headers["anthropic-version"] == "2026-10-21")
        let body = captured.json
        #expect(body["model"] as? String == "claude-opus-5-5")
        #expect((body["max_tokens"] as? Int ?? 0) >= 1024)
        #expect((body["system"] as? String)?.hasPrefix("System") == true)
        // Sampling settings are rejected by the current API version, so none is sent.
        #expect(body["temperature"] == nil)
        #expect(body["top_p"] == nil)
        let messages = body["messages"] as? [[String: Any]]
        #expect(messages?.first?["role"] as? String == "user")
        #expect(messages?.first?["content"] as? String == "User")
    }

    @Test func anthropicRefusalAndRejectedKey() async {
        let refusal = AnthropicProvider(apiKey: "k", model: "claude-opus-5-5", transport: MockAITransport(status: 200, body: "{\"content\":[],\"stop_reason\":\"refusal\"}"))
        await #expect(throws: AIError.refused) {
            _ = try await refusal.complete(system: "s", user: "u", maxTokens: 10, json: false)
        }
        let rejected = AnthropicProvider(apiKey: "k", model: "claude-opus-5-5", transport: MockAITransport(status: 401, body: "{\"type\":\"error\",\"error\":{\"type\":\"authentication_error\",\"message\":\"invalid x-api-key\"}}"))
        await #expect(throws: AIError.keyRejected("Anthropic")) {
            _ = try await rejected.complete(system: "s", user: "u", maxTokens: 10, json: false)
        }
    }

    @Test func openAIRequestShapeAnswerAndRejectedKey() async throws {
        let captured = Captured()
        let transport = MockAITransport(
            status: 200,
            body: "{\"status\":\"completed\",\"output\":[{\"type\":\"reasoning\",\"summary\":[]},{\"type\":\"message\",\"content\":[{\"type\":\"output_text\",\"text\":\"{\\\"items\\\":[]}\"}]}]}",
            capture: { url, headers, body in captured.set(url, headers, body) }
        )
        let provider = OpenAIProvider(apiKey: "test-key-not-real", model: "gpt-6-luna", transport: transport)
        let text = try await provider.complete(system: "System", user: "User", maxTokens: 100, json: true)
        #expect(text == "{\"items\":[]}")
        #expect(captured.url?.absoluteString == "https://api.openai.com/v1/responses")
        #expect(captured.headers["Authorization"] == "Bearer test-key-not-real")
        #expect(captured.json["input"] as? String == "User")
        #expect((captured.json["text"] as? [String: Any])?["format"] != nil)

        let rejected = OpenAIProvider(apiKey: "k", model: "gpt-6-luna", transport: MockAITransport(status: 401, body: "{\"error\":{\"message\":\"Incorrect API key provided\",\"type\":\"invalid_request_error\",\"code\":\"invalid_api_key\"}}"))
        do {
            _ = try await rejected.complete(system: "s", user: "u", maxTokens: 10, json: false)
            Issue.record("Expected an error")
        } catch let error as AIError {
            #expect(error == .keyRejected("OpenAI"))
            #expect(error.plainMessage == "Your key was rejected by OpenAI.")
        } catch {
            Issue.record("Unexpected error type")
        }
    }

    @Test func geminiKeyTravelsInAHeaderAndBadKeysAreNamed() async throws {
        let captured = Captured()
        let transport = MockAITransport(
            status: 200,
            body: "{\"candidates\":[{\"content\":{\"parts\":[{\"text\":\"Hi\"}]},\"finishReason\":\"STOP\"}]}",
            capture: { url, headers, body in captured.set(url, headers, body) }
        )
        let provider = GeminiProvider(apiKey: "test-key-not-real", model: "gemini-3.5-flash-lite", transport: transport)
        #expect(try await provider.complete(system: "System", user: "User", maxTokens: 100, json: true) == "Hi")
        #expect(captured.url?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent")
        #expect(captured.url?.query == nil)
        #expect(captured.headers["x-goog-api-key"] == "test-key-not-real")

        // Google answers a bad key with HTTP 400, sometimes wrapped in an array.
        let body = "[{\"error\":{\"code\":400,\"message\":\"API key not valid. Please pass a valid API key.\",\"status\":\"INVALID_ARGUMENT\"}}]"
        let rejected = GeminiProvider(apiKey: "k", model: "gemini-3.5-flash-lite", transport: MockAITransport(status: 400, body: body))
        await #expect(throws: AIError.keyRejected("Gemini")) {
            _ = try await rejected.complete(system: "s", user: "u", maxTokens: 10, json: false)
        }
    }

    @Test func compatibleEndpointUsesChatCompletionsAtTheBaseURL() async throws {
        let captured = Captured()
        let transport = MockAITransport(status: 200, body: "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"Hi\"}}]}", capture: { url, headers, body in captured.set(url, headers, body) })
        let provider = OpenAICompatibleProvider(apiKey: "", model: "local-model", baseURL: "http://localhost:8080/v1/", transport: transport)
        #expect(try await provider.complete(system: "System", user: "User", maxTokens: 100, json: false) == "Hi")
        #expect(captured.url?.absoluteString == "http://localhost:8080/v1/chat/completions")
        #expect(captured.headers["Authorization"] == nil)

        let unset = OpenAICompatibleProvider(apiKey: "", model: "m", baseURL: " ", transport: transport)
        do {
            _ = try await unset.complete(system: "s", user: "u", maxTokens: 10, json: false)
            Issue.record("Expected an error")
        } catch {
            #expect((error as? AIError)?.plainMessage.contains("base URL") == true)
        }
    }

    @Test func serverAndRateErrorsAreExplained() {
        #expect(CloudHTTP.error(status: 429, body: nil, provider: "OpenAI") == .rateLimited("OpenAI"))
        #expect(CloudHTTP.error(status: 529, body: nil, provider: "Anthropic") == .providerBusy("Anthropic"))
        #expect(CloudHTTP.error(status: 402, body: nil, provider: "Anthropic") == .billing("Anthropic"))
        #expect(CloudHTTP.error(status: 403, body: nil, provider: "Gemini") == .keyRejected("Gemini"))
    }

    @Test func keysAreMaskedForDisplayAndStayOutOfDefaults() {
        #expect(Keychain.masked("sk-abcdefghijklmnop1234") == "sk-...1234")
        #expect(!Keychain.masked("short").contains("short"))
        let defaults = UserDefaults.scratch()
        let settings = AppSettings(defaults: defaults)
        settings.aiModels = ["anthropic": "claude-opus-5-5"]
        settings.compatibleBaseURL = "https://example.com/v1"
        let secrets = InMemorySecretStore()
        secrets.setSecret("sk-secret-value-not-real", for: AIProviderKind.anthropic.keychainAccount)
        let dump = defaults.dictionaryRepresentation().map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        #expect(!dump.contains("sk-secret-value-not-real"))
    }

    @Test func usageMeterCountsRequestsAndTokens() {
        let meter = AIUsageMeter(defaults: .scratch(), now: { Fixtures.date("2026-12-10T12:00:00Z") })
        #expect(meter.canCall(cap: 1))
        meter.record(promptCharacters: 400, responseCharacters: 400)
        #expect(meter.requestsThisMonth == 1)
        #expect(meter.tokensThisMonth == 200)
        #expect(meter.callsToday == 1)
        #expect(!meter.canCall(cap: 1))
        #expect(!meter.canCall(cap: 0))
    }
}

/// Collects what a provider sent to the mock transport.
final class Captured: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var url: URL?
    private(set) var headers: [String: String] = [:]
    private(set) var body = Data()

    func set(_ url: URL, _ headers: [String: String], _ body: Data) {
        lock.lock()
        self.url = url
        self.headers = headers
        self.body = body
        lock.unlock()
    }

    var json: [String: Any] {
        ((try? JSONSerialization.jsonObject(with: body)) as? [String: Any]) ?? [:]
    }
}

import Foundation
import os
#if canImport(FoundationModels)
import FoundationModels

/// Guided-generation shape for digests. Properties are generated in declaration order.
@available(iOS 26.0, *)
@Generable(description: "A short digest of football stories written only from the supplied items")
struct GeneratedDigest {
    @Guide(description: "Between three and six items", .maximumCount(6))
    var items: [GeneratedDigestItem]
}

@available(iOS 26.0, *)
@Generable(description: "One digest item")
struct GeneratedDigestItem {
    @Guide(description: "Short headline")
    var headline: String
    @Guide(description: "One or two sentences using only facts found in the supplied items")
    var blurb: String
    @Guide(description: "Strong for three or more independent sources, Mixed for two, Thin for one", .anyOf(["Strong", "Mixed", "Thin"]))
    var confidence: String
    @Guide(description: "Refs of the supplied items that support this item, copied exactly, such as S3", .minimumCount(1))
    var sourceLinks: [String]
}

/// Apple's on-device model through the Foundation Models framework (iOS 26 and later).
/// Free, private and keyless. The context window is 4,096 tokens per session, so callers send at
/// most 12 short items per digest.
@available(iOS 26.0, *)
struct AppleOnDeviceProvider: AIProvider {
    func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String {
        guard SystemLanguageModel.default.availability == .available else {
            throw AIError.unavailable(AIAvailability.current().message)
        }
        let session = LanguageModelSession(instructions: system)
        do {
            if json {
                let response = try await session.respond(to: user, generating: GeneratedDigest.self)
                let items = response.content.items.map { item in
                    [
                        "headline": item.headline,
                        "blurb": item.blurb,
                        "confidence": item.confidence,
                        "sourceLinks": item.sourceLinks
                    ] as [String: Any]
                }
                let data = try JSONSerialization.data(withJSONObject: ["items": items])
                return String(data: data, encoding: .utf8) ?? "{\"items\":[]}"
            }
            let response = try await session.respond(to: user, options: GenerationOptions(maximumResponseTokens: maxTokens))
            return response.content
        } catch let error as AIError {
            throw error
        } catch {
            // The error type only, never the prompt, so nothing the user reads ends up in the log.
            Logger(subsystem: "manager0001", category: "ai").error("On-device generation failed: \(String(describing: type(of: error)), privacy: .public) \(String(describing: error).prefix(300), privacy: .public)")
            throw Self.map(error)
        }
    }

    /// Apps built with Xcode 27 receive `LanguageModelError` on iOS 27 and the older
    /// `LanguageModelSession.GenerationError` on iOS 26, so both are handled.
    static func map(_ error: Error) -> AIError {
        if #available(iOS 27.0, *), let modelError = error as? LanguageModelError {
            switch modelError {
            case .guardrailViolation, .refusal:
                return .refused
            case .contextSizeExceeded:
                return .badResponse(L("There was too much text for the on-device model."))
            case .unsupportedLanguageOrLocale:
                return .unavailable(L("On-device AI does not support this language yet."))
            case .rateLimited:
                return .rateLimited(L("On-device AI"))
            default:
                return .badResponse(L("On-device AI could not finish. Try again."))
            }
        }
        if let generation = error as? LanguageModelSession.GenerationError {
            switch generation {
            case .guardrailViolation, .refusal:
                return .refused
            case .exceededContextWindowSize:
                return .badResponse(L("There was too much text for the on-device model."))
            case .unsupportedLanguageOrLocale:
                return .unavailable(L("On-device AI does not support this language yet."))
            case .assetsUnavailable:
                return .unavailable(AIAvailabilityState.modelNotReady.message)
            case .rateLimited:
                return .rateLimited(L("On-device AI"))
            default:
                return .badResponse(L("On-device AI could not finish. Try again."))
            }
        }
        // Anything else comes from the system's model manager, for example when the model's files
        // are not installed (as in a simulator that reports the model as available).
        return .unavailable(L("Apple's on-device model could not be used just now. Try again later."))
    }
}
#endif

enum OnDeviceProviderFactory {
    /// Returns the on-device provider when this OS has the Foundation Models framework.
    static func make() -> AIProvider? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return AppleOnDeviceProvider()
        }
        #endif
        return nil
    }
}

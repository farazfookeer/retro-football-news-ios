import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Whether Apple's on-device model can be used right now, in plain words.
enum AIAvailabilityState: Equatable {
    case available
    case deviceNotEligible
    case appleIntelligenceOff
    case modelNotReady

    var message: String {
        switch self {
        case .available: return L("On-device AI ready")
        case .deviceNotEligible: return L("This iPhone doesn't support Apple Intelligence")
        case .appleIntelligenceOff: return L("Turn on Apple Intelligence in Settings to use on-device AI")
        case .modelNotReady: return L("Apple's model is still downloading. Try again later.")
        }
    }
}

/// Checked at launch and each time the app returns to the foreground.
/// The Foundation Models framework needs iOS 26 or later; on iOS 17 to 25 the device is reported as not eligible.
enum AIAvailability {
    static func current() -> AIAvailabilityState {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .available
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible: return .deviceNotEligible
                case .appleIntelligenceNotEnabled: return .appleIntelligenceOff
                case .modelNotReady: return .modelNotReady
                @unknown default: return .deviceNotEligible
                }
            @unknown default:
                return .deviceNotEligible
            }
        }
        #endif
        return .deviceNotEligible
    }
}

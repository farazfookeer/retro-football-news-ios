import Foundation

/// Looks up a label in the string catalogue for the app's current language.
/// The English text is the key, so anything without a translation falls back to English.
/// Supported languages: English (British), Spanish, Italian, German and French.
func L(_ key: String.LocalizationValue) -> String {
    String(localized: key)
}

/// Facts about the language the app is running in.
enum AppLanguage {
    static let supported = ["en", "es", "it", "de", "fr"]

    /// Two-letter code of the language the interface is shown in.
    static var code: String {
        let preferred = Bundle.main.preferredLocalizations.first ?? "en"
        let short = String(preferred.prefix(2)).lowercased()
        return supported.contains(short) ? short : "en"
    }

    /// Locale for dates and numbers. English is always British English.
    static var locale: Locale {
        switch code {
        case "es": return Locale(identifier: "es_ES")
        case "it": return Locale(identifier: "it_IT")
        case "de": return Locale(identifier: "de_DE")
        case "fr": return Locale(identifier: "fr_FR")
        default: return Locale(identifier: "en_GB")
        }
    }

    /// How the language is named in instructions to an AI model.
    static var nameForAI: String {
        switch code {
        case "es": return "Spanish (Spain)"
        case "it": return "Italian"
        case "de": return "German"
        case "fr": return "French"
        default: return "British English"
        }
    }
}

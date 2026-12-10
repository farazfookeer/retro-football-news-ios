import SwiftUI

/// Confidence rating for a Scout Report item.
enum Confidence: String, Codable, CaseIterable {
    case strong = "Strong"
    case mixed = "Mixed"
    case thin = "Thin"

    /// Strong needs three or more independent sources, Mixed two, Thin one.
    static func forSourceCount(_ count: Int) -> Confidence {
        if count >= 3 { return .strong }
        if count == 2 { return .mixed }
        return .thin
    }

    var colour: Color {
        switch self {
        case .strong: return CM.strong
        case .mixed: return CM.mixed
        case .thin: return CM.thin
        }
    }

    var rank: Int {
        switch self {
        case .strong: return 3
        case .mixed: return 2
        case .thin: return 1
        }
    }
}

struct ConfidenceChip: View {
    var confidence: Confidence

    var body: some View {
        Text(confidence.rawValue)
            .font(.custom("Verdana-Bold", size: 10, relativeTo: .caption2))
            .foregroundStyle(.black)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(confidence.colour)
            .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Confidence \(confidence.rawValue)")
    }
}

/// W/D/L square: green, yellow or red.
struct ResultChip: View {
    var letter: String
    var size: CGFloat = 20

    private var colour: Color {
        switch letter {
        case "W": return CM.good
        case "D": return CM.mixed
        case "L": return CM.bad
        default: return CM.dim
        }
    }

    private var spoken: String {
        switch letter {
        case "W": return "Won"
        case "D": return "Drew"
        case "L": return "Lost"
        default: return "Not played"
        }
    }

    var body: some View {
        Text(letter)
            .font(.custom("Verdana-Bold", fixedSize: size * 0.6))
            .foregroundStyle(.black)
            .frame(width: size, height: size)
            .background(colour)
            .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
    }
}

#Preview("Chips") {
    VStack(spacing: 10) {
        HStack {
            ConfidenceChip(confidence: .strong)
            ConfidenceChip(confidence: .mixed)
            ConfidenceChip(confidence: .thin)
        }
        HStack(spacing: 3) {
            ResultChip(letter: "W")
            ResultChip(letter: "D")
            ResultChip(letter: "L")
        }
    }
    .padding()
    .background(CM.panel)
}

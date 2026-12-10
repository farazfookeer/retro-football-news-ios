import SwiftUI

/// Small cyan tag marking AI-written content: "AI · on-device" or "AI · <provider>".
struct AIBadge: View {
    var provider: String

    var body: some View {
        Text(verbatim: "AI · \(provider)")
            .font(.custom("Verdana-Bold", size: 10, relativeTo: .caption2))
            .foregroundStyle(.black)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(CM.ai)
            .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Written by AI, \(provider)"))
    }
}

/// Small tag for non-English items.
struct LanguageTag: View {
    var code: String

    var body: some View {
        Text(code.uppercased())
            .font(.custom("Verdana-Bold", size: 9, relativeTo: .caption2))
            .foregroundStyle(CM.ink)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .overlay(Rectangle().stroke(CM.dim, lineWidth: 1))
            .accessibilityLabel(L("Language \(code)"))
    }
}

/// Small text tag used for competition codes and rumour labels.
struct TextTag: View {
    var text: String
    var fill: Color = CM.deep
    var ink: Color = CM.ink

    var body: some View {
        Text(text)
            .font(.custom("Verdana-Bold", size: 9, relativeTo: .caption2))
            .foregroundStyle(ink)
            .lineLimit(1)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(fill)
            .overlay(Rectangle().stroke(Color.black.opacity(0.6), lineWidth: 1))
    }
}

#Preview("AIBadge") {
    HStack {
        AIBadge(provider: "on-device")
        AIBadge(provider: "Anthropic")
        LanguageTag(code: "es")
        TextTag(text: "UCL")
        TextTag(text: "RUMOUR", fill: CM.select, ink: .black)
    }
    .padding()
    .background(CM.panel)
}

import SwiftUI

/// Blue gradient bar with a title and right-aligned meta text ("Evening edition, updated 18:52").
/// On club screens the bar takes the club's colours instead.
struct SectionBar: View {
    var title: String
    var meta: String = ""
    var primaryHex: String? = nil

    private var colours: [Color] {
        if let primaryHex, let rgb = RGB(hex: primaryHex) {
            let dark = rgb.darkened(by: 0.3)
            return [Color(hexString: rgb.hexString), Color(hexString: dark.hexString)]
        }
        return [CM.barTop, CM.barBottom]
    }

    private var textColour: Color {
        guard let primaryHex else { return CM.ink }
        return Contrast.headerText(primaryHex: primaryHex) == .white ? .white : .black
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                titleText
                Spacer(minLength: 8)
                metaText
            }
            VStack(alignment: .leading, spacing: 1) {
                titleText
                metaText
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(minHeight: 28)
        .background(LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom))
        .bevel(width: 1, light: Color.white.opacity(0.45), dark: Color.black.opacity(0.55))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var titleText: some View {
        Text(title)
            .font(CMFont.section)
            .foregroundStyle(textColour)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    @ViewBuilder private var metaText: some View {
        if !meta.isEmpty {
            Text(meta)
                .font(CMFont.small)
                .foregroundStyle(textColour.opacity(0.9))
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
        }
    }
}

#Preview("SectionBar") {
    VStack(spacing: 8) {
        SectionBar(title: "News Inbox", meta: "Evening edition, updated 18:52")
        SectionBar(title: "Fixtures", meta: "Match data as of 22 Sep 2026", primaryHex: "C8102E")
        SectionBar(title: "Results", meta: "Match data as of 22 Sep 2026", primaryHex: "FFFFFF")
    }
    .padding()
    .background(CM.background)
}

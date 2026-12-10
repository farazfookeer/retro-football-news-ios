import SwiftUI

/// Team-coloured band with the generated badge, the club name and the manager line.
struct ClubHeader: View {
    var name: String
    var code: String
    var founded: Int?
    var primaryHex: String
    var secondaryHex: String
    var managerLine: String
    var isNew: Bool = false
    var compact: Bool = false

    private var textColour: Color {
        Contrast.headerText(primaryHex: primaryHex) == .white ? .white : .black
    }

    private var gradient: LinearGradient {
        let base = RGB(hex: primaryHex) ?? RGB(r: 0.11, g: 0.18, b: 0.47)
        let dark = base.darkened(by: 0.3)
        return LinearGradient(
            colors: [Color(hexString: base.hexString), Color(hexString: dark.hexString)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        HStack(spacing: 10) {
            ClubBadge(code: code, founded: founded, primaryHex: primaryHex, secondaryHex: secondaryHex, size: compact ? 44 : 56)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(name)
                        .font(.custom("Verdana-Bold", size: compact ? 24 : 30, relativeTo: .title))
                        .foregroundStyle(textColour)
                        .shadow(color: textColour == .white ? .black : .clear, radius: 0, x: 2, y: 2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    if isNew {
                        NewTag()
                    }
                }
                Text(managerLine)
                    .font(CMFont.small)
                    .foregroundStyle(textColour.opacity(0.92))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, compact ? 5 : 7)
        .background(gradient)
        .bevel(width: 1, light: Color.white.opacity(0.5), dark: Color.black.opacity(0.6))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Small tag for clubs that were not in the 2001/02 game database.
struct NewTag: View {
    var body: some View {
        Text("NEW")
            .font(.custom("Verdana-Bold", fixedSize: 9))
            .foregroundStyle(.black)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(CM.select)
            .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
            .accessibilityLabel("New club, not in the classic database")
    }
}

#Preview("ClubHeader") {
    VStack(spacing: 8) {
        ClubHeader(
            name: "Liverpool", code: "LIV", founded: 1892, primaryHex: "C8102E", secondaryHex: "F6EB61",
            managerLine: "Manager: Faraz | 3rd in Premier League | Next: Leeds"
        )
        ClubHeader(
            name: "Real Madrid", code: "RMA", founded: 1902, primaryHex: "FFFFFF", secondaryHex: "FEBE10",
            managerLine: "Manager: Faraz | 2nd in La Liga | Next: Betis"
        )
        ClubHeader(
            name: "RB Leipzig", code: "RBL", founded: 2009, primaryHex: "DD0741", secondaryHex: "001F47",
            managerLine: "Manager: Faraz | 5th in Bundesliga | Next: Köln", isNew: true, compact: true
        )
    }
    .padding()
    .background(CM.background)
}

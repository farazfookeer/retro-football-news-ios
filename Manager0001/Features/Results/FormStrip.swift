import SwiftUI

/// Last five results for a club, newest first, as W/D/L squares.
struct FormStrip: View {
    var name: String
    var swatchHex: String
    var form: [String]

    /// One complete spoken sentence for each case, so each can be translated whole.
    private var spoken: String {
        if form.isEmpty { return L("\(name) form, newest first: no results yet") }
        let letters = form.joined(separator: " ")
        return L("\(name) form, newest first: \(letters)")
    }

    var body: some View {
        HStack(spacing: 6) {
            Rectangle()
                .fill(Color(hexString: swatchHex))
                .frame(width: 10, height: 10)
                .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                .accessibilityHidden(true)
            Text(name)
                .font(CMFont.metaBold)
                .foregroundStyle(CM.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            if form.isEmpty {
                Text(L("No results yet")).font(CMFont.small).foregroundStyle(CM.dim)
            }
            HStack(spacing: 2) {
                ForEach(Array(form.enumerated()), id: \.offset) { _, letter in
                    ResultChip(letter: letter, size: 18)
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 30)
        .background(CM.deep)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

extension Array where Element == MatchRecord {
    /// A club's last five results in all competitions, newest first.
    func form(for slug: String) -> [String] {
        filter { $0.involves(slug) && $0.isPlayed }
            .sorted { $0.date > $1.date }
            .prefix(5)
            .compactMap { $0.outcome(for: slug) }
    }
}

#Preview("FormStrip") {
    VStack(spacing: 2) {
        FormStrip(name: "Liverpool", swatchHex: "C8102E", form: ["L", "W", "W", "D", "W"])
        FormStrip(name: "Real Madrid", swatchHex: "FFFFFF", form: [])
    }
    .padding()
    .background(CM.background)
}

import SwiftUI

/// One inbox line: date, subject (bold only while unread) and "Category | Team | Source".
/// The selected row turns solid yellow with black text.
struct MessageRow: View {
    var dateText: String
    var subject: String
    var meta: String
    var isUnread: Bool
    var isSelected: Bool
    var isAlt: Bool
    var language: String? = nil
    var tag: String? = nil
    var spoken: String

    var body: some View {
        let ink: Color = isSelected ? .black : CM.ink
        let dim: Color = isSelected ? .black : CM.dim
        HStack(alignment: .top, spacing: 6) {
            Text(dateText)
                .font(CMFont.small)
                .foregroundStyle(dim)
                .frame(width: 44, alignment: .leading)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(subject)
                    .font(isUnread ? CMFont.bold(14) : CMFont.regular(14))
                    .foregroundStyle(ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 4) {
                    if let tag {
                        TextTag(text: tag, fill: CM.select, ink: .black)
                    }
                    if let language, language != AppLanguage.code {
                        Text(language.uppercased())
                            .font(.custom("Verdana-Bold", size: 9, relativeTo: .caption2))
                            .foregroundStyle(ink)
                            .padding(.horizontal, 3)
                            .overlay(Rectangle().stroke(dim, lineWidth: 1))
                    }
                    Text(meta)
                        .font(CMFont.small)
                        .foregroundStyle(dim)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(isSelected ? CM.select : (isAlt ? CM.rowAlt : CM.row))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Display values for one fixture or result line.
struct FixtureRowModel: Identifiable, Hashable {
    var id: String
    var dateText: String
    var timeText: String
    var home: String
    var away: String
    var scoreText: String?
    var note: String?
    var competitionTag: String
    var venueTag: String?
    var result: String?
    var isPlayed: Bool
}

/// Date, time, home v away (classic names if on), score or kick-off time and an H/A tag.
struct FixtureRow: View {
    var model: FixtureRowModel
    var isAlt: Bool
    var tinted: Color? = nil

    var body: some View {
        HStack(spacing: 5) {
            VStack(alignment: .leading, spacing: 1) {
                Text(model.dateText)
                    .font(CMFont.small)
                    .foregroundStyle(CM.dim)
                    .lineLimit(1)
                TextTag(text: model.competitionTag)
            }
            .frame(width: 76, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(model.home) v \(model.away)")
                    .font(CMFont.table)
                    .foregroundStyle(CM.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let note = model.note {
                    Text(note)
                        .font(CMFont.small)
                        .foregroundStyle(CM.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 2)
            if let venue = model.venueTag {
                // "H" and "A" are the stored values; the letter shown follows the app's language.
                Text(venue == "H" ? String(localized: "venue.home", defaultValue: "H") : String(localized: "venue.away", defaultValue: "A"))
                    .font(CMFont.smallBold)
                    .foregroundStyle(CM.dim)
                    .frame(width: 12)
                    .accessibilityLabel(venue == "H" ? L("Home") : L("Away"))
            }
            Text(model.scoreText ?? model.timeText)
                .font(model.isPlayed ? CMFont.tableBold : CMFont.table)
                .monospacedDigit()
                .foregroundStyle(scoreColour)
                .frame(minWidth: 44, alignment: .trailing)
                .lineLimit(1)
            if let result = model.result {
                ResultChip(letter: result, size: 18)
            }
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(tinted ?? (isAlt ? CM.rowAlt : CM.row))
        .accessibilityElement(children: .combine)
    }

    private var scoreColour: Color {
        guard model.isPlayed else { return CM.dim }
        switch model.result {
        case "W": return CM.good
        case "L": return CM.bad
        default: return CM.ink
        }
    }
}

/// Column widths shared by the table header and rows so the numbers line up like a spreadsheet.
enum TableColumns {
    static let pos: CGFloat = 26
    static let num: CGFloat = 22
    static let gd: CGFloat = 34
    static let pts: CGFloat = 28
    /// Narrow screens drop goals for and against to keep the club name readable.
    static func showsGoals(width: CGFloat) -> Bool { width >= 400 }
}

/// Display values for one league table line.
struct TableRowModel: Identifiable, Hashable {
    var id: String
    var position: Int
    var name: String
    var played: Int
    var won: Int
    var drawn: Int
    var lost: Int
    var goalsFor: Int
    var goalsAgainst: Int
    var points: Int
    var hasAdjustment: Bool = false
    var highlightHex: String? = nil
    var favouriteHex: String? = nil
    var zone: Color? = nil
    var isNew: Bool = false

    var goalDifference: Int { goalsFor - goalsAgainst }
}

/// Position, club, P, W, D, L, GF, GA, GD, Pts with fixed-width right-aligned numbers.
struct TableRowView: View {
    var model: TableRowModel
    var isAlt: Bool
    var showsGoals: Bool

    private var highlightInk: Color? {
        guard let hex = model.highlightHex else { return nil }
        return Contrast.readableText(onHex: hex) == .white ? .white : .black
    }

    var body: some View {
        let ink = highlightInk ?? CM.ink
        HStack(spacing: 0) {
            Rectangle()
                .fill(model.zone ?? Color.clear)
                .frame(width: 4)
                .accessibilityHidden(true)
            Text("\(model.position)")
                .frame(width: TableColumns.pos, alignment: .trailing)
            HStack(spacing: 4) {
                if let hex = model.favouriteHex {
                    Rectangle()
                        .fill(Color(hexString: hex))
                        .frame(width: 9, height: 9)
                        .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                        .accessibilityHidden(true)
                }
                Text(model.name + (model.hasAdjustment ? " *" : ""))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if model.isNew { NewTag() }
            }
            .padding(.leading, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            number(model.played)
            number(model.won)
            number(model.drawn)
            number(model.lost)
            if showsGoals {
                number(model.goalsFor)
                number(model.goalsAgainst)
            }
            Text(model.goalDifference > 0 ? "+\(model.goalDifference)" : "\(model.goalDifference)")
                .foregroundStyle(highlightInk ?? (model.goalDifference > 0 ? CM.good : (model.goalDifference < 0 ? CM.bad : CM.ink)))
                .frame(width: TableColumns.gd, alignment: .trailing)
            Text("\(model.points)")
                .font(CMFont.tableBold)
                .frame(width: TableColumns.pts, alignment: .trailing)
                .padding(.trailing, 4)
        }
        .font(CMFont.table)
        .monospacedDigit()
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(model.highlightHex.map { Color(hexString: $0) } ?? (isAlt ? CM.rowAlt : CM.row))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            L("\(model.position). \(model.name). Played \(model.played), won \(model.won), drawn \(model.drawn), lost \(model.lost), goal difference \(model.goalDifference), \(model.points) points")
        )
        .accessibilityAddTraits(.isButton)
    }

    private func number(_ value: Int) -> some View {
        Text("\(value)").frame(width: TableColumns.num, alignment: .trailing)
    }
}

#Preview("Rows") {
    VStack(spacing: 0) {
        MessageRow(
            dateText: "10 Dec", subject: "Slot rues flat display in Porto defeat", meta: "News | Liverpool | BBC Sport",
            isUnread: true, isSelected: false, isAlt: false, spoken: "Unread. Liverpool. Slot rues flat display. From BBC Sport."
        )
        MessageRow(
            dateText: "9 Dec", subject: "Frimpong linked with Juventus switch", meta: "Gossip | Liverpool | Sky Sports",
            isUnread: false, isSelected: true, isAlt: true, tag: "RUMOUR", spoken: "Read. Liverpool."
        )
        FixtureRow(
            model: FixtureRowModel(
                id: "1", dateText: "Sat 5 Dec", timeText: "15:00", home: "Liverpool", away: "Chelsea", scoreText: "0-2",
                note: nil, competitionTag: "LGE", venueTag: "H", result: "L", isPlayed: true
            ),
            isAlt: false
        )
        FixtureRow(
            model: FixtureRowModel(
                id: "2", dateText: "Wed 16 Dec", timeText: "20:00", home: "Porto", away: "Liverpool", scoreText: nil,
                note: "League phase MD6", competitionTag: "UCL", venueTag: "A", result: nil, isPlayed: false
            ),
            isAlt: true
        )
        TableRowView(
            model: TableRowModel(
                id: "liverpool", position: 3, name: "Liverpool", played: 15, won: 9, drawn: 3, lost: 3,
                goalsFor: 30, goalsAgainst: 16, points: 30, highlightHex: "C8102E", zone: CM.zoneCL
            ),
            isAlt: false, showsGoals: true
        )
        TableRowView(
            model: TableRowModel(
                id: "leeds", position: 4, name: "Leeds", played: 15, won: 8, drawn: 4, lost: 3,
                goalsFor: 22, goalsAgainst: 15, points: 28, hasAdjustment: true, zone: CM.zoneCL
            ),
            isAlt: true, showsGoals: true
        )
    }
    .background(CM.background)
}

import SwiftUI

/// A club's season at a glance: record, goal difference, form and recent matches.
/// Shown as a square game-style panel, not a sliding iOS sheet.
struct ClubSeasonSheet: View {
    var row: TableRow
    var leagueCode: String
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let team = app.team(row.teamSlug)
        let name = app.displayName(row.teamSlug, fallback: row.teamName)
        let league = leagueCode == LeagueTables.championsLeagueKey ? "Champions League league phase" : LeagueInfo.name(for: leagueCode)
        let recent = app.matches
            .filter { $0.involves(row.teamSlug) && $0.isPlayed && (leagueCode == LeagueTables.championsLeagueKey ? $0.competition == Competition.championsLeague.rawValue : $0.competition == Competition.league.rawValue) }
            .sorted { $0.date > $1.date }
            .prefix(6)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let team {
                    ClubHeader(
                        name: name, code: team.code, founded: team.founded, primaryHex: team.primaryHex,
                        secondaryHex: team.secondaryHex, managerLine: "\(Wording.ordinal(row.position)) in \(league)",
                        isNew: app.names.isNew(team.slug), compact: true
                    )
                } else {
                    Text("\(name): \(Wording.ordinal(row.position)) in \(league)")
                        .font(CMFont.bodyBold)
                        .foregroundStyle(CM.ink)
                }
                HStack(spacing: 12) {
                    stat("Played", "\(row.played)")
                    stat("Won", "\(row.won)", CM.good)
                    stat("Drawn", "\(row.drawn)")
                    stat("Lost", "\(row.lost)", CM.bad)
                    stat("Points", "\(row.points)", CM.select)
                }
                HStack(spacing: 12) {
                    stat("For", "\(row.goalsFor)")
                    stat("Against", "\(row.goalsAgainst)")
                    stat("Goal diff", row.goalDifference > 0 ? "+\(row.goalDifference)" : "\(row.goalDifference)", row.goalDifference > 0 ? CM.good : (row.goalDifference < 0 ? CM.bad : CM.ink))
                }
                FormStrip(name: "Form, newest first", swatchHex: team?.primaryHex ?? "1D2F78", form: row.form)
                if row.adjustment != 0 {
                    Text("Points adjustment: \(row.adjustment > 0 ? "+" : "")\(row.adjustment). \(row.adjustmentReason ?? "")")
                        .font(CMFont.meta)
                        .foregroundStyle(CM.select)
                }
                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.element.key) { index, match in
                        FixtureRow(model: MatchDisplay.row(match, perspective: row.teamSlug, app: app, showResultChip: true), isAlt: index % 2 == 1)
                    }
                }
            }
            .padding(8)
        }
    }

    private func stat(_ label: String, _ value: String, _ colour: Color = CM.ink) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(CMFont.small).foregroundStyle(CM.dim)
            Text(value).font(CMFont.bodyBold).monospacedDigit().foregroundStyle(colour)
        }
        .accessibilityElement(children: .combine)
    }
}

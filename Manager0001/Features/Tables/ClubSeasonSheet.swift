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
        let league = leagueCode == LeagueTables.championsLeagueKey ? L("Champions League league phase") : LeagueInfo.name(for: leagueCode)
        let ordinal = Wording.ordinal(row.position)
        let signedAdjustment = row.adjustment > 0 ? "+\(row.adjustment)" : "\(row.adjustment)"
        let adjustmentReason = row.adjustmentReason ?? ""
        let recent = app.matches
            .filter { $0.involves(row.teamSlug) && $0.isPlayed && (leagueCode == LeagueTables.championsLeagueKey ? $0.competition == Competition.championsLeague.rawValue : $0.competition == Competition.league.rawValue) }
            .sorted { $0.date > $1.date }
            .prefix(6)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let team {
                    ClubHeader(
                        name: name, code: team.code, founded: team.founded, primaryHex: team.primaryHex,
                        secondaryHex: team.secondaryHex, managerLine: L("\(ordinal) in \(league)"),
                        isNew: app.names.isNew(team.slug), compact: true
                    )
                } else {
                    Text(L("\(name): \(ordinal) in \(league)"))
                        .font(CMFont.bodyBold)
                        .foregroundStyle(CM.ink)
                }
                HStack(spacing: 12) {
                    stat(L("Played"), "\(row.played)")
                    stat(L("Won"), "\(row.won)", CM.good)
                    stat(L("Drawn"), "\(row.drawn)")
                    stat(L("Lost"), "\(row.lost)", CM.bad)
                    stat(L("Points"), "\(row.points)", CM.select)
                }
                HStack(spacing: 12) {
                    stat(L("For"), "\(row.goalsFor)")
                    stat(L("Against"), "\(row.goalsAgainst)")
                    stat(L("Goal diff"), row.goalDifference > 0 ? "+\(row.goalDifference)" : "\(row.goalDifference)", row.goalDifference > 0 ? CM.good : (row.goalDifference < 0 ? CM.bad : CM.ink))
                }
                FormStrip(name: L("Form, newest first"), swatchHex: team?.primaryHex ?? "1D2F78", form: row.form)
                if row.adjustment != 0 {
                    Text(L("Points adjustment: \(signedAdjustment). \(adjustmentReason)"))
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

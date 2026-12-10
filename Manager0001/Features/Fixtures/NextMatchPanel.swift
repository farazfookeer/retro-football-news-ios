import SwiftUI

/// "Next match" line for one club, shown at the top of Fixtures.
struct NextMatchPanel: View {
    var team: Team
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let next = app.nextMatch(for: team.slug)
        let clubName = team.displayName(classic: settings.classicNames)
        HStack(spacing: 8) {
            ClubBadge(code: team.code, founded: team.founded, primaryHex: team.primaryHex, secondaryHex: team.secondaryHex, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(L("Next match: \(clubName)"))
                    .font(CMFont.smallBold)
                    .foregroundStyle(CM.dim)
                    .lineLimit(1)
                if let next {
                    let isHome = next.homeSlug == team.slug
                    let opponent = app.displayName(isHome ? next.awaySlug : next.homeSlug, fallback: isHome ? next.awayName : next.homeName)
                    let competition = Competition(rawValue: next.competition) ?? .other
                    let utcDay = Wording.weekdayDayUTC(next.date)
                    let when = next.hasTime ? Wording.weekdayDay(next.date) + " " + Wording.time(next.date) : L("\(utcDay), time TBC")
                    let competitionName = competition == .league ? LeagueInfo.name(for: team.leagueCode) : competition.displayName
                    Text(isHome ? L("\(opponent) (H)") : L("\(opponent) (A)"))
                        .font(CMFont.metaBold)
                        .foregroundStyle(CM.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(verbatim: "\(when) | \(competitionName)")
                        .font(CMFont.small)
                        .foregroundStyle(CM.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(L("No fixture found."))
                        .font(CMFont.meta)
                        .foregroundStyle(CM.ink)
                }
            }
            Spacer(minLength: 0)
            Text(app.position(of: team).map { Wording.ordinal($0) } ?? "")
                .font(CMFont.metaBold)
                .foregroundStyle(CM.select)
        }
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ClubTint.alt(team.primaryHex) ?? CM.panel)
        .bevel(width: 1, light: Color.white.opacity(0.35), dark: Color.black.opacity(0.6))
        .accessibilityElement(children: .combine)
    }
}

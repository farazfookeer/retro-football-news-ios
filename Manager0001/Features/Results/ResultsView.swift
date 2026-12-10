import SwiftUI

/// This season's completed matches for followed clubs in all competitions, newest first, with a
/// W/D/L chip per row and a last-five form strip per club.
struct ResultsView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var club: String??
    @State private var competition: Competition?

    private var currentClub: String? { MatchFilterBar.effectiveClub(club, activeClub: settings.activeClub) }

    private var clubResults: [MatchRecord] {
        let slugs: Set<String> = currentClub.map { [$0] } ?? Set(settings.favourites)
        return app.matches
            .filter { $0.isPlayed && (slugs.contains($0.homeSlug) || slugs.contains($0.awaySlug)) }
            .sorted { $0.date > $1.date }
    }

    private var results: [MatchRecord] {
        guard let competition else { return clubResults }
        return clubResults.filter { $0.competition == competition.rawValue }
    }

    private var availableCompetitions: [Competition] {
        let present = Set(clubResults.map { $0.competition })
        return Competition.allCases.filter { present.contains($0.rawValue) }
    }

    var body: some View {
        let tintHex = app.team(currentClub)?.primaryHex ?? app.headerTeam?.primaryHex
        let formTeams: [Team] = currentClub.flatMap { app.team($0) }.map { [$0] } ?? app.followed
        VStack(spacing: 0) {
            SectionBar(title: L("Results"), meta: app.matchDataMeta, primaryHex: tintHex)
            MissingDataNote(club: currentClub)
            MatchFilterBar(club: $club, competition: $competition, available: availableCompetitions)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(formTeams, id: \.slug) { team in
                        FormStrip(name: team.displayName(classic: settings.classicNames), swatchHex: team.primaryHex, form: app.matches.form(for: team.slug))
                    }
                    if results.isEmpty {
                        EmptyStateLine(text: app.followed.isEmpty ? L("No clubs selected.") : L("No results yet this season."))
                    }
                    ForEach(Array(results.enumerated()), id: \.element.key) { index, match in
                        let perspective = MatchDisplay.perspective(for: match, filter: currentClub, favourites: settings.favourites)
                        FixtureRow(
                            model: MatchDisplay.row(match, perspective: perspective, app: app, showResultChip: true),
                            isAlt: index % 2 == 1,
                            tinted: index % 2 == 1 ? ClubTint.alt(tintHex) : ClubTint.row(tintHex)
                        )
                    }
                }
            }
            .refreshable { app.refresh() }
            .background(ClubTint.alt(tintHex) ?? CM.panel)
            .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
        }
        .onChange(of: settings.activeClub) { _, _ in club = nil }
    }
}

#Preview("Results") {
    PreviewShell { ResultsView() }
}

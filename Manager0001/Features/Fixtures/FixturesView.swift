import SwiftUI

/// Every fixture this season for followed clubs in all competitions, past and upcoming, in one
/// list with a "Today" divider that the list opens on.
struct FixturesView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var club: String??
    @State private var competition: Competition?

    private var currentClub: String? { MatchFilterBar.effectiveClub(club, activeClub: settings.activeClub) }

    private var clubMatches: [MatchRecord] {
        let slugs: Set<String> = currentClub.map { [$0] } ?? Set(settings.favourites)
        return app.matches.filter { slugs.contains($0.homeSlug) || slugs.contains($0.awaySlug) }
    }

    private var matches: [MatchRecord] {
        guard let competition else { return clubMatches }
        return clubMatches.filter { $0.competition == competition.rawValue }
    }

    private var availableCompetitions: [Competition] {
        let present = Set(clubMatches.map { $0.competition })
        return Competition.allCases.filter { present.contains($0.rawValue) }
    }

    var body: some View {
        let tintHex = app.team(currentClub)?.primaryHex ?? app.headerTeam?.primaryHex
        let today = Calendar.current.startOfDay(for: Date())
        let past = matches.filter { $0.date < today }
        let upcoming = matches.filter { $0.date >= today }
        let todayDate = Wording.gameDate(Date())
        VStack(spacing: 0) {
            SectionBar(title: L("Fixtures"), meta: app.matchDataMeta, primaryHex: tintHex)
            MissingDataNote(club: currentClub)
            MatchFilterBar(club: $club, competition: $competition, available: availableCompetitions)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(past.enumerated()), id: \.element.key) { index, match in
                            fixtureRow(match, index: index, tintHex: tintHex)
                        }
                        VStack(spacing: 0) {
                            Text(L("Today, \(todayDate)"))
                                .font(CMFont.metaBold)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity, minHeight: 26)
                                .background(CM.select)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(nextMatchTeams, id: \.slug) { team in
                                NextMatchPanel(team: team)
                            }
                        }
                        .id("today")
                        if matches.isEmpty {
                            EmptyStateLine(text: app.followed.isEmpty ? L("No clubs selected.") : L("No fixtures found. Press and hold Continue to load match data."))
                        }
                        ForEach(Array(upcoming.enumerated()), id: \.element.key) { index, match in
                            fixtureRow(match, index: index, tintHex: tintHex)
                        }
                    }
                }
                .refreshable { app.refresh() }
                .background(ClubTint.alt(tintHex) ?? CM.panel)
                .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
                .onAppear {
                    DispatchQueue.main.async { proxy.scrollTo("today", anchor: .top) }
                }
                .onChange(of: matches.count) { _, _ in
                    proxy.scrollTo("today", anchor: .top)
                }
            }
        }
        .onChange(of: settings.activeClub) { _, _ in club = nil }
    }

    private var nextMatchTeams: [Team] {
        if let currentClub, let team = app.team(currentClub) { return [team] }
        return app.followed
    }

    private func fixtureRow(_ match: MatchRecord, index: Int, tintHex: String?) -> some View {
        let perspective = MatchDisplay.perspective(for: match, filter: currentClub, favourites: settings.favourites)
        return FixtureRow(
            model: MatchDisplay.row(match, perspective: perspective, app: app, showResultChip: false),
            isAlt: index % 2 == 1,
            tinted: index % 2 == 1 ? ClubTint.alt(tintHex) : ClubTint.row(tintHex)
        )
    }
}

#Preview("Fixtures") {
    PreviewShell { FixturesView() }
}

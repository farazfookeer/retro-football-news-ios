import SwiftUI

/// Step 2 of the picker: tick clubs with bevel checkboxes, each row showing the club's colour
/// square and today's league position. Search looks across all five leagues, grouped by league.
struct TeamPickerView: View {
    @Binding var leagueCode: String
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var search = ""

    private func clubs(in code: String) -> [Team] {
        let all = app.teams.filter { $0.leagueCode == code }
        let table = app.tables[code] ?? []
        let position = Dictionary(table.map { ($0.teamSlug, $0.position) }, uniquingKeysWith: { a, _ in a })
        return all.sorted { (position[$0.slug] ?? 99, $0.shortName) < (position[$1.slug] ?? 99, $1.shortName) }
    }

    private func matches(_ team: Team) -> Bool {
        let needle = TextFold.key(search)
        guard !needle.isEmpty else { return true }
        let names = [team.shortName, team.name, team.classicName ?? ""] + team.aliases
        return names.contains { TextFold.key($0).contains(needle) }
    }

    var body: some View {
        let searching = !search.trimmingCharacters(in: .whitespaces).isEmpty
        let followedCount = app.followed.count
        let maxFavourites = AppSettings.maxFavourites
        VStack(spacing: 0) {
            HStack(spacing: 3) {
                ForEach(LeagueInfo.all) { league in
                    BevelButton(title: league.code, selected: !searching && leagueCode == league.code, expands: true) {
                        leagueCode = league.code
                        search = ""
                    }
                    .accessibilityLabel(league.name)
                }
            }
            .padding(3)
            .background(CM.deep)
            HStack(spacing: 6) {
                SunkenField(placeholder: L("Search all clubs"), text: $search)
                Text(L("Favourites \(followedCount) of \(maxFavourites)"))
                    .font(CMFont.smallBold)
                    .foregroundStyle(CM.select)
                    .fixedSize()
            }
            .padding(3)
            .background(CM.deep)
            ScrollView {
                LazyVStack(spacing: 0) {
                    if searching {
                        let groups = LeagueInfo.all.map { league in (league, clubs(in: league.code).filter(matches)) }.filter { !$0.1.isEmpty }
                        if groups.isEmpty {
                            EmptyStateLine(text: L("No club matches that search."))
                        }
                        ForEach(groups, id: \.0.code) { league, teams in
                            heading(league.name)
                            rows(teams, code: league.code)
                        }
                    } else {
                        heading(LeagueInfo.name(for: leagueCode))
                        rows(clubs(in: leagueCode), code: leagueCode)
                    }
                }
            }
            .background(CM.panel)
            .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(CMFont.metaBold)
            .foregroundStyle(CM.select)
            .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
            .padding(.horizontal, 8)
            .background(CM.deep)
            .accessibilityAddTraits(.isHeader)
    }

    private func rows(_ teams: [Team], code: String) -> some View {
        ForEach(Array(teams.enumerated()), id: \.element.slug) { index, team in
            let position = app.position(of: team).map { Wording.ordinal($0) } ?? "-"
            let isNew = settings.classicNames && !team.inClassicDatabase
            let name = team.displayName(classic: settings.classicNames)
            let newTag = L("(NEW)")
            BevelCheckbox(
                label: isNew ? "\(name)  \(newTag)" : name,
                isOn: settings.favourites.contains(team.slug),
                swatchHex: team.primaryHex,
                detail: position
            ) {
                app.toggleFollow(team.slug)
            }
            .padding(.horizontal, 8)
            .background(index % 2 == 1 ? CM.rowAlt : CM.row)
        }
    }
}

import SwiftUI

enum TableSort: String {
    case position, name, played, won, drawn, lost, goalsFor, goalsAgainst, goalDifference, points
}

/// This season's table for each league, computed from results, with followed clubs highlighted in
/// their colours and zone markers down the left edge. Tap a club for its season form.
struct LeagueTablesView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays
    @State private var sort: TableSort = .position
    @State private var ascending = true

    private var tabs: [(code: String, label: String)] {
        var list = LeagueInfo.all.map { (code: $0.code, label: $0.code) }
        let followed = Set(settings.favourites)
        if let ucl = app.tables[LeagueTables.championsLeagueKey], ucl.contains(where: { followed.contains($0.teamSlug) }) {
            list.append((code: LeagueTables.championsLeagueKey, label: "UCL"))
        }
        return list
    }

    private var rows: [TableRow] {
        let base = app.tables[app.tablesLeague] ?? []
        let sorted: [TableRow]
        switch sort {
        case .position: sorted = base.sorted { $0.position < $1.position }
        case .name: sorted = base.sorted { app.displayName($0.teamSlug, fallback: $0.teamName) < app.displayName($1.teamSlug, fallback: $1.teamName) }
        case .played: sorted = base.sorted { ($0.played, -$0.position) > ($1.played, -$1.position) }
        case .won: sorted = base.sorted { ($0.won, -$0.position) > ($1.won, -$1.position) }
        case .drawn: sorted = base.sorted { ($0.drawn, -$0.position) > ($1.drawn, -$1.position) }
        case .lost: sorted = base.sorted { ($0.lost, -$0.position) > ($1.lost, -$1.position) }
        case .goalsFor: sorted = base.sorted { ($0.goalsFor, -$0.position) > ($1.goalsFor, -$1.position) }
        case .goalsAgainst: sorted = base.sorted { ($0.goalsAgainst, -$0.position) > ($1.goalsAgainst, -$1.position) }
        case .goalDifference: sorted = base.sorted { ($0.goalDifference, -$0.position) > ($1.goalDifference, -$1.position) }
        case .points: sorted = base.sorted { ($0.points, -$0.position) > ($1.points, -$1.position) }
        }
        let naturalAscending = sort == .position || sort == .name
        return ascending == naturalAscending ? sorted : sorted.reversed()
    }

    var body: some View {
        @Bindable var app = app
        let code = app.tablesLeague
        let zones = TableZones.zones(for: code)
        let followed = Set(settings.favourites)
        let title = code == LeagueTables.championsLeagueKey ? L("Champions League league phase") : LeagueInfo.name(for: code)
        GeometryReader { geo in
            let showsGoals = TableColumns.showsGoals(width: geo.size.width)
            VStack(spacing: 0) {
                SectionBar(title: title, meta: app.matchDataMeta)
                HStack(spacing: 3) {
                    ForEach(tabs, id: \.code) { tab in
                        BevelButton(title: tab.label, selected: code == tab.code, expands: true) {
                            app.tablesLeague = tab.code
                            sort = .position
                            ascending = true
                        }
                        .accessibilityLabel(tab.code == LeagueTables.championsLeagueKey ? L("Champions League") : LeagueInfo.name(for: tab.code))
                    }
                }
                .padding(3)
                .background(CM.deep)
                headerRow(showsGoals: showsGoals)
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if rows.isEmpty {
                            EmptyStateLine(text: L("No table yet. Press and hold Continue to load match data."))
                        }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            let team = app.team(row.teamSlug)
                            let isFollowed = followed.contains(row.teamSlug)
                            Button {
                                ClickSound.play()
                                overlays.showModal(title: app.displayName(row.teamSlug, fallback: row.teamName)) {
                                    ClubSeasonSheet(row: row, leagueCode: code)
                                        .environment(app)
                                        .environment(settings)
                                }
                            } label: {
                                TableRowView(
                                    model: TableRowModel(
                                        id: row.teamSlug,
                                        position: row.position,
                                        name: app.displayName(row.teamSlug, fallback: row.teamName),
                                        played: row.played, won: row.won, drawn: row.drawn, lost: row.lost,
                                        goalsFor: row.goalsFor, goalsAgainst: row.goalsAgainst, points: row.points,
                                        hasAdjustment: row.adjustment != 0,
                                        highlightHex: isFollowed ? team?.primaryHex : nil,
                                        favouriteHex: isFollowed ? team?.secondaryHex : nil,
                                        zone: zoneColour(position: row.position, zones: zones),
                                        isNew: app.names.isNew(row.teamSlug)
                                    ),
                                    isAlt: index % 2 == 1,
                                    showsGoals: showsGoals
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        footnotes(zones: zones)
                    }
                }
                .refreshable { app.refresh() }
                .background(CM.panel)
                .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
            }
        }
    }

    private func headerRow(showsGoals: Bool) -> some View {
        HStack(spacing: 0) {
            header(String(localized: "table.position", defaultValue: "No"), .position).frame(width: TableColumns.pos + 8)
            header(L("Club"), .name, alignment: .leading)
            header(L("P"), .played).frame(width: TableColumns.num)
            header(L("W"), .won).frame(width: TableColumns.num)
            header(L("D"), .drawn).frame(width: TableColumns.num)
            header(L("L"), .lost).frame(width: TableColumns.num)
            if showsGoals {
                header(String(localized: "table.for", defaultValue: "F"), .goalsFor).frame(width: TableColumns.num)
                header(String(localized: "table.against", defaultValue: "A"), .goalsAgainst).frame(width: TableColumns.num)
            }
            header(L("GD"), .goalDifference).frame(width: TableColumns.gd)
            header(L("Pts"), .points).frame(width: TableColumns.pts + 4)
        }
        .background(CM.btnBottom)
    }

    private func header(_ title: String, _ key: TableSort, alignment: Alignment = .center) -> some View {
        SortableHeader(title: title, isActive: sort == key, ascending: ascending, alignment: alignment) {
            if sort == key {
                ascending.toggle()
            } else {
                sort = key
                ascending = key == .position || key == .name
            }
        }
    }

    private func zoneColour(position: Int, zones: TableZones) -> Color? {
        if zones.championsLeague.contains(position) { return CM.zoneCL }
        if let europe = zones.europe, europe.contains(position) { return CM.zoneEurope }
        if let playOff = zones.playOff, playOff.contains(position) { return CM.mixed }
        if let relegation = zones.relegation, relegation.contains(position) { return CM.zoneDrop }
        return nil
    }

    private func footnotes(zones: TableZones) -> some View {
        let adjusted = (app.tables[app.tablesLeague] ?? []).filter { $0.adjustment != 0 }
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(adjusted) { row in
                let name = app.displayName(row.teamSlug, fallback: row.teamName)
                let signed = row.adjustment > 0 ? "+\(row.adjustment)" : "\(row.adjustment)"
                let reason = row.adjustmentReason ?? ""
                Text(abs(row.adjustment) == 1 ? L("* \(name): \(signed) point. \(reason)") : L("* \(name): \(signed) points. \(reason)"))
                    .font(CMFont.small)
                    .foregroundStyle(CM.select)
            }
            Text(zones.note)
                .font(CMFont.small)
                .foregroundStyle(CM.dim)
            Text(L("Table computed in the app from this season's results. Clubs level on points are split by this competition's own rules."))
                .font(CMFont.small)
                .foregroundStyle(CM.dim)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
    }
}

#Preview("Tables") {
    PreviewShell { LeagueTablesView() }
}

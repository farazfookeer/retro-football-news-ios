import SwiftUI

/// Edit any club's two colours and its classic name, with a live header preview.
struct TeamColoursView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays
    @State private var slug: String?
    @State private var primary = ""
    @State private var secondary = ""
    @State private var classic = ""

    private static let swatches = ["C8102E", "EF0107", "DA291C", "6CABDD", "034694", "132257", "0068A8", "004170", "FDE100", "F5A12D", "0BB363", "482E92", "FFFFFF", "000000"]

    private var team: Team? { app.team(slug ?? app.headerTeam?.slug) }

    var body: some View {
        let clubName = team.map { $0.shortName } ?? L("Choose club")
        VStack(spacing: 0) {
            SectionBar(title: L("Team Colours"), meta: L("Colours only. No crests are ever used."))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    PopupMenuButton(
                        label: L("Club: \(clubName)"),
                        items: clubItems,
                        expands: true
                    ) { id in
                        slug = id
                        load()
                    }
                    if let team {
                        ClubHeader(
                            name: classicPreview(team), code: team.code, founded: team.founded,
                            primaryHex: RGB(hex: primary) == nil ? team.primaryHex : primary,
                            secondaryHex: RGB(hex: secondary) == nil ? team.secondaryHex : secondary,
                            managerLine: app.positionText(for: team), isNew: settings.classicNames && !team.inClassicDatabase, compact: true
                        )
                        label(L("Primary colour (hex)"))
                        SunkenField(placeholder: "C8102E", text: $primary)
                        swatchRow { primary = $0 }
                        label(L("Secondary colour (hex)"))
                        SunkenField(placeholder: "FFFFFF", text: $secondary)
                        swatchRow { secondary = $0 }
                        label(L("Classic 2001/02 name"))
                        if team.inClassicDatabase {
                            SunkenField(placeholder: team.shortName, text: $classic, autocapitalise: true)
                            if team.classicUnsure {
                                SettingsNote(text: L("This club may not have been in the 2001/02 database. The name needs checking."))
                            }
                        } else {
                            SettingsNote(text: L("Not in the 2001/02 database: shown under its modern name with a NEW tag."))
                        }
                        HStack(spacing: 6) {
                            BevelButton(title: L("Save"), tint: .green) { save(team) }
                            BevelButton(title: L("Restore defaults")) { restore(team) }
                        }
                    } else {
                        EmptyStateLine(text: L("Choose a club to edit."))
                    }
                }
                .padding(10)
            }
            .background(CM.panel)
        }
        .onAppear { load() }
    }

    private var clubItems: [PopupItem] {
        var items: [PopupItem] = []
        if !app.followed.isEmpty {
            items.append(PopupItem(id: "h-fav", title: L("Favourites"), isHeading: true))
            items += app.followed.map { PopupItem(id: $0.slug, title: $0.shortName, isSelected: team?.slug == $0.slug, swatchHex: $0.primaryHex) }
        }
        for league in LeagueInfo.all {
            items.append(PopupItem(id: "h-\(league.code)", title: league.name, isHeading: true))
            items += app.teams.filter { $0.leagueCode == league.code }.map { PopupItem(id: $0.slug, title: $0.shortName, isSelected: team?.slug == $0.slug, swatchHex: $0.primaryHex) }
        }
        return items
    }

    private func classicPreview(_ team: Team) -> String {
        if settings.classicNames, team.inClassicDatabase, !classic.trimmingCharacters(in: .whitespaces).isEmpty { return classic }
        return team.displayName(classic: settings.classicNames)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(CMFont.metaBold).foregroundStyle(CM.ink)
    }

    private func swatchRow(_ pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Self.swatches, id: \.self) { hex in
                    Button {
                        ClickSound.play()
                        pick(hex)
                    } label: {
                        Rectangle()
                            .fill(Color(hexString: hex))
                            .frame(width: 44, height: 44)
                            .bevel()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Colour \(hex)"))
                }
            }
        }
    }

    private func load() {
        guard let team else { return }
        primary = team.primaryHex
        secondary = team.secondaryHex
        classic = team.classicName ?? ""
    }

    private func save(_ team: Team) {
        guard let first = RGB(hex: primary), let second = RGB(hex: secondary) else {
            overlays.alert(title: L("Team Colours"), text: L("Enter each colour as six hex digits, for example C8102E."))
            return
        }
        team.primaryHex = first.hexString
        team.secondaryHex = second.hexString
        if team.inClassicDatabase {
            let name = classic.trimmingCharacters(in: .whitespaces)
            team.classicName = name.isEmpty ? team.shortName : name
        }
        app.saveTeamEdits()
        load()
    }

    private func restore(_ team: Team) {
        guard let original = AppState.bundledTeams().first(where: { $0.slug == team.slug }) else { return }
        team.primaryHex = original.primaryHex
        team.secondaryHex = original.secondaryHex
        team.classicName = original.classicName
        app.saveTeamEdits()
        load()
    }
}

#Preview("Team Colours") {
    PreviewShell { TeamColoursView() }
}

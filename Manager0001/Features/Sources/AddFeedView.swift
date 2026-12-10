import SwiftUI

/// Form for adding the user's own RSS or Atom feed. The address is checked before it is saved.
struct AddFeedView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays
    @State private var url = ""
    @State private var name = ""
    @State private var scope = "team"
    @State private var teamSlug: String?
    @State private var leagueCode: String?
    @State private var language = "en"
    @State private var checking = false

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: L("Add Feed"), meta: L("RSS 2.0 or Atom"))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    label(L("Feed address"))
                    SunkenField(placeholder: "https://example.com/feed.xml", text: $url, keyboard: .URL)
                    label(L("Name shown as the source"))
                    SunkenField(placeholder: L("My feed"), text: $name, autocapitalise: true)
                    label(L("What is it about?"))
                    HStack(spacing: 3) {
                        BevelButton(title: L("A club"), selected: scope == "team", expands: true) { scope = "team" }
                        BevelButton(title: L("A league"), selected: scope == "league", expands: true) { scope = "league" }
                        BevelButton(title: L("Gossip"), selected: scope == "gossip", expands: true) { scope = "gossip" }
                    }
                    if scope == "team" {
                        PopupMenuButton(
                            label: teamSlug.map { app.displayName($0) } ?? L("Choose club"),
                            items: app.followed.map { PopupItem(id: $0.slug, title: $0.displayName(classic: settings.classicNames), isSelected: teamSlug == $0.slug, swatchHex: $0.primaryHex) },
                            expands: true
                        ) { teamSlug = $0 }
                    }
                    if scope == "league" {
                        PopupMenuButton(
                            label: leagueCode.map { LeagueInfo.name(for: $0) } ?? L("Choose league"),
                            items: LeagueInfo.all.map { PopupItem(id: $0.code, title: $0.name, isSelected: leagueCode == $0.code) },
                            expands: true
                        ) { leagueCode = $0 }
                    }
                    label(L("Language"))
                    HStack(spacing: 3) {
                        ForEach(["en", "es", "it", "de", "fr"], id: \.self) { code in
                            BevelButton(title: code.uppercased(), selected: language == code, expands: true) { language = code }
                        }
                    }
                    Text(L("Only the headline, the feed's own short description, the source, the date and the link are kept. Check the publisher allows its feed to be used this way."))
                        .font(CMFont.small)
                        .foregroundStyle(CM.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        BevelButton(title: checking ? L("Checking...") : L("Add feed"), tint: .green) { add() }
                        BevelButton(title: L("Cancel")) { app.back() }
                    }
                }
                .padding(10)
            }
            .background(CM.panel)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(CMFont.metaBold).foregroundStyle(CM.ink)
    }

    private func add() {
        guard !checking else { return }
        if scope == "team", teamSlug == nil {
            overlays.alert(title: L("Add Feed"), text: L("Choose the club this feed is about."))
            return
        }
        if scope == "league", leagueCode == nil {
            overlays.alert(title: L("Add Feed"), text: L("Choose the league this feed is about."))
            return
        }
        checking = true
        Task {
            let problem = await app.addUserFeed(
                url: url, name: name, scope: scope, teamSlug: scope == "team" ? teamSlug : nil,
                leagueCode: scope == "league" ? leagueCode : nil, language: language
            )
            checking = false
            if let problem {
                overlays.alert(title: L("Add Feed"), text: problem)
            } else {
                app.back()
            }
        }
    }
}

#Preview("Add Feed") {
    PreviewShell { AddFeedView() }
}

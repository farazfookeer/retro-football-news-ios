import SwiftUI

/// General news for each followed league (managers, rulings, wider stories), one tab per league.
struct LeagueNewsView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var league: String?

    private var codes: [String] { app.followedLeagueCodes }
    private var current: String? { league ?? app.headerTeam?.leagueCode ?? codes.first }

    private var items: [NewsItem] {
        guard let current else { return [] }
        return app.news.filter { $0.kind == NewsKind.league && $0.leagueCode == current }
    }

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: L("League News"), meta: app.editionMeta)
            if codes.isEmpty {
                EmptyStateLine(text: L("No leagues followed. Select a club to follow its league."))
                Spacer()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 3) {
                        ForEach(codes, id: \.self) { code in
                            BevelButton(title: LeagueInfo.name(for: code), selected: current == code) { league = code }
                        }
                    }
                    .padding(3)
                }
                .background(CM.deep)
                MessageList(items: items, emptyText: L("No league news in this edition.")) { EmptyView() }
            }
        }
        .onChange(of: settings.activeClub) { _, _ in league = nil }
    }
}

#Preview("League News") {
    PreviewShell { LeagueNewsView() }
}

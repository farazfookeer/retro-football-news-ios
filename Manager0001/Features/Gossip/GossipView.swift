import SwiftUI

/// Rumours for followed clubs, clearly labelled as rumours, with the AI Scout Report at the top.
struct GossipView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var filter: NewsFilter?

    private var current: NewsFilter { NewsFilterButton.effective(filter, activeClub: settings.activeClub) }

    private var items: [NewsItem] {
        let followed = Set(settings.favourites)
        return app.news.filter { item in
            item.kind == NewsKind.gossip && current.accepts(item, followed: followed) { app.team($0)?.leagueCode }
        }
    }

    private var scoutTeam: String? {
        if case .team(let slug) = current { return slug }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: L("Transfer Gossip"), meta: app.editionMeta)
            HStack(spacing: 6) {
                NewsFilterButton(filter: $filter)
                Text(L("Rumours, not confirmed news."))
                    .font(CMFont.meta)
                    .foregroundStyle(CM.select)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(3)
            .background(CM.deep)
            MessageList(items: items, emptyText: L("No rumours for these clubs in this edition.")) {
                ScoutReportPanel(teamSlug: scoutTeam)
            }
        }
        .onChange(of: settings.activeClub) { _, _ in filter = nil }
    }
}

#Preview("Gossip") {
    PreviewShell { GossipView() }
}

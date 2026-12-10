import SwiftUI

/// News for followed clubs as game-style messages, newest first.
struct InboxView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var filter: NewsFilter?

    private var items: [NewsItem] {
        let followed = Set(settings.favourites)
        let current = NewsFilterButton.effective(filter, activeClub: settings.activeClub)
        return app.news.filter { item in
            item.kind != NewsKind.league && current.accepts(item, followed: followed) { app.team($0)?.leagueCode }
        }
    }

    private var statusLine: String {
        let unread = items.filter { !$0.isRead }.count
        let current = NewsFilterButton.effective(filter, activeClub: settings.activeClub)
        let subject: String
        switch current {
        case .all: subject = "Your clubs have"
        case .team(let slug): subject = "\(app.displayName(slug)) have"
        case .league(let code): subject = "Your \(LeagueInfo.name(for: code)) clubs have"
        }
        if unread == 0 { return "\(subject) no new messages." }
        return "\(subject) \(unread) new \(unread == 1 ? "message" : "messages")."
    }

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: "News Inbox", meta: app.editionMeta)
            HStack(spacing: 6) {
                NewsFilterButton(filter: $filter)
                Text(statusLine)
                    .font(CMFont.meta)
                    .foregroundStyle(CM.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(3)
            .background(CM.deep)
            MessageList(items: items, emptyText: emptyText) {
                if settings.briefingEnabled {
                    BriefingPanel()
                }
            }
        }
        .onChange(of: settings.activeClub) { _, _ in filter = nil }
    }

    private var emptyText: String {
        if app.followed.isEmpty { return "No clubs selected. Use the club button above to select league and club." }
        return "No messages. Press and hold Continue to load the latest edition."
    }
}

#Preview("Inbox") {
    PreviewShell { InboxView() }
}

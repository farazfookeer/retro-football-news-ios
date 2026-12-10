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
        // One complete sentence per case so each can be translated whole.
        switch current {
        case .all:
            if unread == 0 { return L("Your clubs have no new messages.") }
            return unread == 1 ? L("Your clubs have 1 new message.") : L("Your clubs have \(unread) new messages.")
        case .team(let slug):
            let name = app.displayName(slug)
            if unread == 0 { return L("\(name) have no new messages.") }
            return unread == 1 ? L("\(name) have 1 new message.") : L("\(name) have \(unread) new messages.")
        case .league(let code):
            let league = LeagueInfo.name(for: code)
            if unread == 0 { return L("Your \(league) clubs have no new messages.") }
            return unread == 1 ? L("Your \(league) clubs have 1 new message.") : L("Your \(league) clubs have \(unread) new messages.")
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: L("News Inbox"), meta: app.editionMeta)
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
        if app.followed.isEmpty { return L("No clubs selected. Use the club button above to select league and club.") }
        return L("No messages. Press and hold Continue to load the latest edition.")
    }
}

#Preview("Inbox") {
    PreviewShell { InboxView() }
}

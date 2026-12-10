import SwiftUI

/// Which stories a screen shows: all followed clubs, one club or one league.
enum NewsFilter: Hashable {
    case all
    case team(String)
    case league(String)

    func accepts(_ item: NewsItem, followed: Set<String>, leagueOf: (String) -> String?) -> Bool {
        switch self {
        case .all:
            return item.teamSlugs.contains(where: followed.contains)
        case .team(let slug):
            return item.teamSlugs.contains(slug)
        case .league(let code):
            return item.teamSlugs.contains { followed.contains($0) && leagueOf($0) == code }
        }
    }
}

/// "Show: All clubs ▾": filter by team, league or all clubs.
struct NewsFilterButton: View {
    @Binding var filter: NewsFilter?
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    static func effective(_ filter: NewsFilter?, activeClub: String?) -> NewsFilter {
        if let filter { return filter }
        if let activeClub { return .team(activeClub) }
        return .all
    }

    var body: some View {
        let current = Self.effective(filter, activeClub: settings.activeClub)
        var items = [PopupItem(id: "all", title: L("All clubs"), isSelected: current == .all)]
        for team in app.followed {
            items.append(PopupItem(id: "team:\(team.slug)", title: team.displayName(classic: settings.classicNames), isSelected: current == .team(team.slug), swatchHex: team.primaryHex))
        }
        for code in app.followedLeagueCodes {
            items.append(PopupItem(id: "league:\(code)", title: LeagueInfo.name(for: code), isSelected: current == .league(code)))
        }
        let label: String
        switch current {
        case .all: label = L("All clubs")
        case .team(let slug): label = app.displayName(slug)
        case .league(let code): label = LeagueInfo.name(for: code)
        }
        return PopupMenuButton(label: L("Show: \(label)"), items: items, minHeight: 44) { id in
            if id == "all" {
                filter = .all
            } else if id.hasPrefix("team:") {
                filter = .team(String(id.dropFirst(5)))
            } else if id.hasPrefix("league:") {
                filter = .league(String(id.dropFirst(7)))
            }
        }
    }
}

/// The inbox-style message list. On wide layouts the list sits on the left with the reader on the right.
struct MessageList<Header: View>: View {
    var items: [NewsItem]
    var emptyText: String
    @ViewBuilder var header: () -> Header
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        GeometryReader { geo in
            let wide = sizeClass == .regular && geo.size.width >= 700
            if wide {
                HStack(spacing: 0) {
                    list(wide: true)
                        .frame(width: max(320, geo.size.width * 0.42))
                    Rectangle().fill(CM.deep).frame(width: 3)
                    Group {
                        if let link = app.selectedLink, items.contains(where: { $0.link == link }) {
                            MessageDetailView(link: link, embedded: true)
                        } else {
                            VStack(spacing: 0) {
                                EmptyStateLine(text: L("Select a message to read it."))
                                Spacer()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CM.panel)
                }
            } else {
                list(wide: false)
            }
        }
    }

    private func list(wide: Bool) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                header()
                if items.isEmpty {
                    EmptyStateLine(text: emptyText)
                }
                ForEach(Array(items.enumerated()), id: \.element.link) { index, item in
                    Button {
                        ClickSound.play()
                        app.selectedLink = item.link
                        app.markRead(item)
                        if !wide { app.go(.message(item.link)) }
                    } label: {
                        row(item, index: index)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .refreshable { app.refresh() }
        .background(CM.panel)
        .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
    }

    private func row(_ item: NewsItem, index: Int) -> some View {
        let followed = Set(settings.favourites)
        let slug = item.teamSlugs.first(where: followed.contains) ?? item.teamSlugs.first
        let subject = slug.map { app.displayName($0) } ?? LeagueInfo.name(for: item.leagueCode)
        let category: String
        switch item.kind {
        case NewsKind.gossip: category = L("Gossip")
        case NewsKind.league: category = L("League")
        default: category = L("News")
        }
        let isToday = Calendar.current.isDateInToday(item.published)
        // Spoken line built from complete localised parts: "Unread. Liverpool. Title. From Sky Sports, 2 hours ago."
        let source = item.source
        let ago = Wording.ago(item.published)
        var spokenParts = [
            item.isRead ? L("Read.") : L("Unread."),
            "\(subject).",
            "\(item.title).",
            L("From \(source), \(ago).")
        ]
        if item.kind == NewsKind.gossip { spokenParts.append(L("Rumour, not confirmed.")) }
        let spoken = spokenParts.joined(separator: " ")
        return MessageRow(
            dateText: isToday ? Wording.time(item.published) : Wording.shortDay(item.published),
            subject: item.title,
            meta: "\(category) | \(subject) | \(item.source)",
            isUnread: !item.isRead,
            isSelected: app.selectedLink == item.link,
            isAlt: index % 2 == 1,
            language: item.language,
            tag: item.kind == NewsKind.gossip ? L("RUMOUR") : nil,
            spoken: spoken
        )
    }
}

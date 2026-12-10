import SwiftUI

/// The feeds and match files behind each club and league: whether each one is on or off, when it
/// last loaded and how many items it returned. The user can add their own RSS feeds.
struct SourcesView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let catalogue = FeedCatalogue.load()
        let on = app.feeds.filter { $0.isEnabled }.count
        let total = app.feeds.count
        let verified = catalogue.verified
        VStack(spacing: 0) {
            SectionBar(title: L("Sources"), meta: app.editionMeta)
            HStack(spacing: 6) {
                BevelButton(title: L("Add feed...")) { app.go(.addFeed) }
                Text(L("\(on) of \(total) feeds on"))
                    .font(CMFont.meta)
                    .foregroundStyle(CM.ink)
                Spacer(minLength: 0)
            }
            .padding(3)
            .background(CM.deep)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    group(L("Match data"))
                    matchData
                    ForEach(app.followed, id: \.slug) { team in
                        let feeds = app.feeds.filter { $0.teamSlug == team.slug && !$0.isUserAdded }
                        if !feeds.isEmpty {
                            group(team.displayName(classic: settings.classicNames))
                            ForEach(Array(feeds.enumerated()), id: \.element.url) { index, feed in feedRow(feed, index: index) }
                        }
                    }
                    ForEach(app.followedLeagueCodes, id: \.self) { code in
                        let feeds = app.feeds.filter { $0.scope == "league" && $0.leagueCode == code && !$0.isUserAdded }
                        if !feeds.isEmpty {
                            group(LeagueInfo.name(for: code))
                            ForEach(Array(feeds.enumerated()), id: \.element.url) { index, feed in feedRow(feed, index: index) }
                        }
                    }
                    let gossip = app.feeds.filter { $0.scope == "gossip" && $0.teamSlug == nil && !$0.isUserAdded }
                    if !gossip.isEmpty {
                        group(L("Transfer gossip"))
                        ForEach(Array(gossip.enumerated()), id: \.element.url) { index, feed in feedRow(feed, index: index) }
                    }
                    let mine = app.feeds.filter { $0.isUserAdded }
                    if !mine.isEmpty {
                        group(L("My feeds"))
                        ForEach(Array(mine.enumerated()), id: \.element.url) { index, feed in feedRow(feed, index: index) }
                    }
                    if app.feeds.isEmpty {
                        EmptyStateLine(text: L("No feeds yet. Select a club to follow and its feeds appear here."))
                    }
                    group(L("Checked and left out (\(verified))"))
                    ForEach(catalogue.dropped, id: \.self) { dropped in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dropped.url).font(CMFont.small).foregroundStyle(CM.ink).lineLimit(2)
                            Text(dropped.reason).font(CMFont.small).foregroundStyle(CM.dim)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CM.rowAlt)
                    }
                }
            }
            .refreshable { app.refresh() }
            .background(CM.panel)
            .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
        }
    }

    private func group(_ title: String) -> some View {
        Text(title)
            .font(CMFont.metaBold)
            .foregroundStyle(CM.select)
            .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
            .padding(.horizontal, 8)
            .background(CM.deep)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var matchData: some View {
        let meta = app.matchDataMeta
        VStack(alignment: .leading, spacing: 3) {
            Text(L("\(meta). Leagues and the Champions League come from fixturedownload.com, free for personal use. The open files from openfootball are the fallback and can lag behind real results by weeks."))
                .font(CMFont.small)
                .foregroundStyle(CM.ink)
            ForEach(settings.matchFileStatus.keys.sorted(), id: \.self) { label in
                HStack {
                    Text(label).font(CMFont.small).foregroundStyle(CM.ink)
                    Spacer()
                    Text(settings.matchFileStatus[label] ?? "")
                        .font(CMFont.small)
                        .foregroundStyle((settings.matchFileStatus[label] ?? "") == L("No open data found") ? CM.select : CM.dim)
                }
            }
            ForEach(settings.unmatchedNames, id: \.self) { name in
                Text(L("Unmatched club name: \(name)"))
                    .font(CMFont.smallBold)
                    .foregroundStyle(CM.bad)
            }
            ForEach(app.followed, id: \.slug) { team in
                let clubName = team.displayName(classic: settings.classicNames)
                HStack {
                    Text(L("\(clubName) calendar")).font(CMFont.small).foregroundStyle(CM.ink)
                    Spacer()
                    Text((team.calendarURL ?? "").isEmpty ? L("No calendar address set") : (settings.calendarStatus[team.slug] ?? L("Not loaded yet")))
                        .font(CMFont.small)
                        .foregroundStyle(CM.dim)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CM.row)
    }

    private func feedRow(_ feed: Feed, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                BevelCheckbox(label: feed.name, isOn: feed.isEnabled, detail: feed.language == "en" ? nil : feed.language.uppercased()) {
                    app.setFeed(feed, enabled: !feed.isEnabled)
                }
                if feed.isUserAdded {
                    Button {
                        ClickSound.play()
                        app.removeFeed(feed)
                    } label: {
                        Text(L("Remove"))
                    }
                    .buttonStyle(BevelButtonStyle(minHeight: 36, horizontalPadding: 8, font: CMFont.smallBold))
                }
            }
            Text(status(feed))
                .font(CMFont.small)
                .foregroundStyle(feed.lastError == nil ? CM.dim : CM.bad)
                .padding(.leading, 28)
            if let note = feed.note {
                Text(note)
                    .font(CMFont.small)
                    .foregroundStyle(CM.dim)
                    .padding(.leading, 28)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(index % 2 == 1 ? CM.rowAlt : CM.row)
    }

    private func status(_ feed: Feed) -> String {
        guard feed.isEnabled else { return L("Off") }
        guard let fetched = feed.lastFetched else { return L("On. Not loaded yet.") }
        let ago = Wording.ago(fetched)
        if let error = feed.lastError { return L("On. Last try \(ago): \(error)") }
        let count = feed.lastItemCount
        return count == 1 ? L("On. Loaded \(ago), 1 item.") : L("On. Loaded \(ago), \(count) items.")
    }
}

#Preview("Sources") {
    PreviewShell { SourcesView() }
}

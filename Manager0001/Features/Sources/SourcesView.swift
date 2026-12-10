import SwiftUI

/// The feeds and match files behind each club and league: whether each one is on or off, when it
/// last loaded and how many items it returned. The user can add their own RSS feeds.
struct SourcesView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let catalogue = FeedCatalogue.load()
        VStack(spacing: 0) {
            SectionBar(title: "Sources", meta: app.editionMeta)
            HStack(spacing: 6) {
                BevelButton(title: "Add feed...") { app.go(.addFeed) }
                Text("\(app.feeds.filter { $0.isEnabled }.count) of \(app.feeds.count) feeds on")
                    .font(CMFont.meta)
                    .foregroundStyle(CM.ink)
                Spacer(minLength: 0)
            }
            .padding(3)
            .background(CM.deep)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    group("Match data (openfootball, public domain)")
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
                        group("Transfer gossip")
                        ForEach(Array(gossip.enumerated()), id: \.element.url) { index, feed in feedRow(feed, index: index) }
                    }
                    let mine = app.feeds.filter { $0.isUserAdded }
                    if !mine.isEmpty {
                        group("My feeds")
                        ForEach(Array(mine.enumerated()), id: \.element.url) { index, feed in feedRow(feed, index: index) }
                    }
                    if app.feeds.isEmpty {
                        EmptyStateLine(text: "No feeds yet. Select a club to follow and its feeds appear here.")
                    }
                    group("Checked and left out (\(catalogue.verified))")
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
        VStack(alignment: .leading, spacing: 3) {
            Text(app.matchDataMeta + ". Community-maintained files can lag behind real results by days or weeks.")
                .font(CMFont.small)
                .foregroundStyle(CM.ink)
            ForEach(settings.matchFileStatus.keys.sorted(), id: \.self) { label in
                HStack {
                    Text(label).font(CMFont.small).foregroundStyle(CM.ink)
                    Spacer()
                    Text(settings.matchFileStatus[label] ?? "")
                        .font(CMFont.small)
                        .foregroundStyle((settings.matchFileStatus[label] ?? "").contains("No open data") ? CM.select : CM.dim)
                }
            }
            ForEach(settings.unmatchedNames, id: \.self) { name in
                Text("Unmatched club name: \(name)")
                    .font(CMFont.smallBold)
                    .foregroundStyle(CM.bad)
            }
            ForEach(app.followed, id: \.slug) { team in
                HStack {
                    Text("\(team.displayName(classic: settings.classicNames)) calendar").font(CMFont.small).foregroundStyle(CM.ink)
                    Spacer()
                    Text((team.calendarURL ?? "").isEmpty ? "No calendar address set" : (settings.calendarStatus[team.slug] ?? "Not loaded yet"))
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
                        Text("Remove")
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
        guard feed.isEnabled else { return "Off" }
        guard let fetched = feed.lastFetched else { return "On. Not loaded yet." }
        if let error = feed.lastError { return "On. Last try \(Wording.ago(fetched)): \(error)" }
        return "On. Loaded \(Wording.ago(fetched)), \(feed.lastItemCount) \(feed.lastItemCount == 1 ? "item" : "items")."
    }
}

#Preview("Sources") {
    PreviewShell { SourcesView() }
}

import SwiftUI

/// The message view: a "From:" line (the source), the subject, the feed's own short description
/// and a link button to the original article.
struct MessageDetailView: View {
    var link: String
    var embedded: Bool = false
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var translating = false

    var body: some View {
        VStack(spacing: 0) {
            if !embedded {
                SectionBar(title: L("Message"), meta: app.editionMeta)
            }
            if let item = app.item(link: link) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        headerLines(item)
                        Rectangle().fill(CM.dim.opacity(0.4)).frame(height: 1)
                        Text(item.title)
                            .font(CMFont.bold(17, relativeTo: .headline))
                            .foregroundStyle(CM.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let translated = item.translatedTitle {
                            HStack(alignment: .top, spacing: 6) {
                                AIBadge(provider: app.aiBadgeLabel ?? L("translation"))
                                Text(translated)
                                    .font(CMFont.body)
                                    .foregroundStyle(CM.ai)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if !item.summary.isEmpty {
                            Text(item.summary)
                                .font(CMFont.body)
                                .foregroundStyle(CM.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text(L("The source gave no summary. Open the article to read on."))
                                .font(CMFont.meta)
                                .foregroundStyle(CM.dim)
                        }
                        if item.kind == NewsKind.gossip {
                            Text(L("Rumour, not confirmed news."))
                                .font(CMFont.metaBold)
                                .foregroundStyle(CM.select)
                        }
                        if !item.alsoReportedBy.isEmpty {
                            let others = item.alsoReportedBy.joined(separator: ", ")
                            Text(L("Also reported by: \(others)"))
                                .font(CMFont.meta)
                                .foregroundStyle(CM.dim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        let source = item.source
                        HStack(spacing: 6) {
                            BevelButton(title: L("Read at \(source)")) { app.open(item.link) }
                            if item.language != AppLanguage.code, item.translatedTitle == nil {
                                BevelButton(title: translating ? L("Translating...") : L("Translate")) {
                                    guard !translating else { return }
                                    translating = true
                                    Task {
                                        await app.translate(item)
                                        translating = false
                                    }
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(10)
                }
                .background(CM.panel)
                .onAppear { app.markRead(item) }
            } else {
                EmptyStateLine(text: L("This message is no longer in the inbox."))
                Spacer()
            }
        }
    }

    private func headerLines(_ item: NewsItem) -> some View {
        let followed = Set(settings.favourites)
        let clubs = item.teamSlugs.filter(followed.contains).map { app.displayName($0) }
        return VStack(alignment: .leading, spacing: 3) {
            line(L("From:"), item.source)
            line(L("Date:"), "\(Wording.gameDate(item.published)) \(Wording.time(item.published))")
            if !clubs.isEmpty { line(L("Re:"), clubs.joined(separator: ", ")) }
            if item.language != AppLanguage.code {
                HStack(spacing: 6) {
                    Text(L("Language:")).font(CMFont.meta).foregroundStyle(CM.dim).frame(width: 74, alignment: .leading)
                    LanguageTag(code: item.language)
                }
            }
        }
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label).font(CMFont.meta).foregroundStyle(CM.dim).frame(width: 74, alignment: .leading)
            Text(value).font(CMFont.metaBold).foregroundStyle(CM.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}

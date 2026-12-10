import SwiftUI
import WidgetKit

/// Small and medium widget: the newest story for the primary club, themed to the club's colours.
struct HeadlineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HeadlineWidget", provider: SnapshotProvider()) { entry in
            HeadlineWidgetView(entry: entry)
        }
        .configurationDisplayName("Latest Headline")
        .description("The newest story for your primary club.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct HeadlineWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let snapshot = entry.snapshot
        WidgetFrame(title: snapshot.clubName, snapshot: snapshot) {
            HStack(alignment: .top, spacing: 8) {
                if family == .systemMedium {
                    ClubBadge(code: snapshot.clubCode, founded: snapshot.founded, primaryHex: snapshot.primaryHex, secondaryHex: snapshot.secondaryHex, size: 52)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if let headline = snapshot.headline {
                        if headline.isGossip {
                            Text(L("RUMOUR"))
                                .font(.custom("Verdana-Bold", size: 9))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 3)
                                .background(CM.select)
                        }
                        Text(headline.title)
                            .font(.custom("Verdana-Bold", size: family == .systemMedium ? 14 : 12))
                            .foregroundStyle(CM.ink)
                            .lineLimit(family == .systemMedium ? 3 : 4)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        Text(L("From: \(headline.source)"))
                            .font(.custom("Verdana", size: 10))
                            .foregroundStyle(CM.dim)
                            .lineLimit(1)
                    } else {
                        Text(L("No messages."))
                            .font(.custom("Verdana", size: 12))
                            .foregroundStyle(CM.ink)
                    }
                }
            }
        }
    }
}

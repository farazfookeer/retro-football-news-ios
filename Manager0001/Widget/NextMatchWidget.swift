import SwiftUI
import WidgetKit

/// Small widget: the primary club's next fixture with date, time and today's league position.
struct NextMatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextMatchWidget", provider: SnapshotProvider()) { entry in
            NextMatchWidgetView(entry: entry)
        }
        .configurationDisplayName("Next Match")
        .description("Your primary club's next fixture and league position.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct NextMatchWidgetView: View {
    var entry: SnapshotEntry

    var body: some View {
        let snapshot = entry.snapshot
        WidgetFrame(title: L("Next Match"), snapshot: snapshot) {
            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.clubName)
                    .font(.custom("Verdana-Bold", size: 14))
                    .foregroundStyle(CM.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let next = snapshot.nextMatch {
                    Text(next.isHome ? L("v \(next.opponent) (H)") : L("v \(next.opponent) (A)"))
                        .font(.custom("Verdana-Bold", size: 13))
                        .foregroundStyle(CM.select)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(WidgetText.day(next.kickOff, hasTime: next.hasTime))
                        .font(.custom("Verdana", size: 11))
                        .foregroundStyle(CM.dim)
                        .lineLimit(2)
                    Text(next.competition)
                        .font(.custom("Verdana-Bold", size: 9))
                        .foregroundStyle(CM.ink)
                        .padding(.horizontal, 3)
                        .overlay(Rectangle().stroke(CM.dim, lineWidth: 1))
                } else {
                    Text(L("No fixture found."))
                        .font(.custom("Verdana", size: 12))
                        .foregroundStyle(CM.ink)
                }
                Spacer(minLength: 0)
                Text(snapshot.positionText)
                    .font(.custom("Verdana", size: 10))
                    .foregroundStyle(CM.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

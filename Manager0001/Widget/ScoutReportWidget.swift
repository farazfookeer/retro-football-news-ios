import SwiftUI
import WidgetKit

/// Medium widget: the top two AI Scout items with confidence chips, or the top two gossip
/// headlines if AI is not available.
struct ScoutReportWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScoutReportWidget", provider: SnapshotProvider()) { entry in
            ScoutReportWidgetView(entry: entry)
        }
        .configurationDisplayName("Scout Report")
        .description("The top two scout items for your primary club.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct ScoutReportWidgetView: View {
    var entry: SnapshotEntry

    var body: some View {
        let snapshot = entry.snapshot
        WidgetFrame(title: snapshot.scoutIsAI ? L("AI Scout Report") : L("Transfer Gossip"), snapshot: snapshot) {
            VStack(alignment: .leading, spacing: 6) {
                if snapshot.scoutLines.isEmpty {
                    Text(L("No rumours in this edition."))
                        .font(.custom("Verdana", size: 12))
                        .foregroundStyle(CM.ink)
                }
                ForEach(Array(snapshot.scoutLines.prefix(2).enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 6) {
                        if let confidence = line.confidence {
                            Text(WidgetText.confidenceLabel(confidence))
                                .font(.custom("Verdana-Bold", size: 9))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(WidgetText.confidenceColour(confidence))
                                .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                        }
                        Text(line.headline)
                            .font(.custom("Verdana-Bold", size: 12))
                            .foregroundStyle(CM.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    if snapshot.scoutIsAI {
                        Text(verbatim: "AI · " + (snapshot.aiProviderLabel ?? L("scout")))
                            .font(.custom("Verdana-Bold", size: 9))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 4)
                            .background(CM.ai)
                    }
                    Text(L("Rumours, not confirmed news."))
                        .font(.custom("Verdana", size: 9))
                        .foregroundStyle(CM.dim)
                        .lineLimit(1)
                }
            }
        }
    }
}

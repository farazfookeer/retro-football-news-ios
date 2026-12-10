import SwiftUI

/// "AI Scout Report" at the top of Transfer Gossip: each item's headline, blurb, confidence chip
/// and source links, always labelled with the AIBadge and never presented as confirmed news.
struct ScoutReportPanel: View {
    /// The club the report is for, or nil for "All clubs".
    var teamSlug: String?
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let digest = app.latestDigest(kind: DigestKind.scout, teamSlug: teamSlug)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(L("AI Scout Report"))
                    .font(CMFont.section)
                    .foregroundStyle(CM.ai)
                if let digest, !digest.provider.isEmpty {
                    AIBadge(provider: digest.provider)
                } else if let label = app.aiBadgeLabel {
                    AIBadge(provider: label)
                }
                Spacer(minLength: 0)
                if app.aiBadgeLabel != nil {
                    BevelButton(title: L("Ask the scout")) { app.refresh(trigger: .askScout) }
                }
            }
            if app.aiBadgeLabel == nil {
                Text(Prompts.noAIMessage)
                    .font(CMFont.meta)
                    .foregroundStyle(CM.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let digest {
                if digest.items.isEmpty {
                    Text(Prompts.nothingSolid)
                        .font(CMFont.body)
                        .foregroundStyle(CM.ink)
                } else {
                    ForEach(digest.items) { item in
                        itemView(item)
                    }
                }
                let ago = Wording.ago(digest.created)
                Text(L("Written \(ago)."))
                    .font(CMFont.small)
                    .foregroundStyle(CM.dim)
            } else if let problem = settings.lastAIError {
                Text(problem)
                    .font(CMFont.meta)
                    .foregroundStyle(CM.select)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(L("No report yet. Tap Ask the scout."))
                    .font(CMFont.meta)
                    .foregroundStyle(CM.ink)
            }
            Text(Prompts.scoutFooter)
                .font(CMFont.small)
                .foregroundStyle(CM.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CM.deep)
        .overlay(Rectangle().stroke(CM.ai.opacity(0.6), lineWidth: 1))
    }

    private func itemView(_ item: ScoutItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                ConfidenceChip(confidence: item.confidenceValue)
                Text(item.headline)
                    .font(CMFont.metaBold)
                    .foregroundStyle(CM.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !item.blurb.isEmpty {
                Text(item.blurb)
                    .font(CMFont.meta)
                    .foregroundStyle(CM.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            FlowRow(spacing: 4) {
                ForEach(item.sourceLinks, id: \.self) { link in
                    Button {
                        ClickSound.play()
                        app.open(link)
                    } label: {
                        Text(app.item(link: link)?.source ?? L("Source"))
                    }
                    .buttonStyle(BevelButtonStyle(minHeight: 30, horizontalPadding: 8, font: CMFont.smallBold))
                    .accessibilityHint(L("Opens the source article"))
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// Simple wrapping row for small buttons.
struct FlowRow: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, width), height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

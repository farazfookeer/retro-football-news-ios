import SwiftUI

/// Optional five-line "Assistant Manager's briefing" at the top of the Inbox.
struct BriefingPanel: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let club = app.activeTeam ?? app.primaryTeam
        let digest = app.latestDigest(kind: DigestKind.briefing, teamSlug: club?.slug)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L("Assistant Manager's briefing"))
                    .font(CMFont.metaBold)
                    .foregroundStyle(CM.ai)
                if let digest, !digest.provider.isEmpty {
                    AIBadge(provider: digest.provider)
                }
                Spacer(minLength: 0)
            }
            if app.aiBadgeLabel == nil {
                Text(Prompts.noAIMessage).font(CMFont.meta).foregroundStyle(CM.dim)
            } else if let digest, !digest.items.isEmpty {
                ForEach(digest.items) { item in
                    Button {
                        if let link = item.sourceLinks.first { app.open(link) }
                    } label: {
                        HStack(alignment: .top, spacing: 6) {
                            Text(verbatim: "-").font(CMFont.meta).foregroundStyle(CM.dim)
                            Text(item.headline)
                                .font(CMFont.meta)
                                .foregroundStyle(CM.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 28)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L("Opens the source"))
                }
                Text(L("AI-written from the sources listed."))
                    .font(CMFont.small)
                    .foregroundStyle(CM.dim)
            } else {
                Text(L("No briefing yet. It is written with the next edition."))
                    .font(CMFont.meta)
                    .foregroundStyle(CM.dim)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CM.deep)
        .overlay(Rectangle().stroke(CM.ai.opacity(0.6), lineWidth: 1))
    }
}

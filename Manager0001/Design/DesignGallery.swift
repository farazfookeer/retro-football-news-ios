import SwiftUI

/// Debug screen showing every design component together, for side-by-side comparison with
/// reference screenshots kept in the repo's Reference folder (never shipped).
struct DesignGallery: View {
    @State private var text = ""
    @State private var ticked = true

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(title: "Design Gallery", meta: "All components")
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    item("TitleStrip and TopBar") {
                        TitleStrip(title: "Manager 26/27 - News Inbox", dateText: "Thu 10 Dec 2026", primaryHex: "C8102E")
                        TopBar(canGoBack: true, canGoForward: false, back: {}, forward: {}, quickAction: {}) {
                            BevelButton(title: "Club: Liverpool ▾", expands: true) {}
                        }
                    }
                    item("ClubHeader and ClubBadge") {
                        ClubHeader(name: "Liverpool", code: "LIV", founded: 1892, primaryHex: "C8102E", secondaryHex: "F6EB61", managerLine: "Manager: You | 3rd in Premier League | Next: Leeds", compact: true)
                        ClubHeader(name: "Real Madrid", code: "RMA", founded: 1902, primaryHex: "FFFFFF", secondaryHex: "FEBE10", managerLine: "Manager: You | 2nd in La Liga | Next: Betis", compact: true)
                        HStack {
                            ClubBadge(code: "INT", founded: 1908, primaryHex: "0068A8", secondaryHex: "000000")
                            ClubBadge(code: "BVB", founded: 1909, primaryHex: "FDE100", secondaryHex: "000000")
                            ClubBadge(code: "PSG", founded: 1970, primaryHex: "004170", secondaryHex: "DA291C")
                            NewTag()
                        }
                    }
                    item("SectionBar") {
                        SectionBar(title: "News Inbox", meta: "Evening edition, updated 18:52")
                        SectionBar(title: "Fixtures", meta: "Match data as of 22 Sep 2026", primaryHex: "C8102E")
                    }
                    item("BevelButton and ContinueButton") {
                        HStack {
                            BevelButton(title: "Back") {}
                            BevelButton(title: "Selected", selected: true) {}
                            BevelButton(title: "Disabled") {}.disabled(true)
                            ContinueButton(action: {}, longPress: {})
                        }
                    }
                    item("MessageRow") {
                        MessageRow(dateText: "10 Dec", subject: "Liverpool beaten 2-0 at home by Chelsea", meta: "News | Liverpool | BBC Sport", isUnread: true, isSelected: false, isAlt: false, spoken: "")
                        MessageRow(dateText: "9 Dec", subject: "Frimpong linked with Juventus switch", meta: "Gossip | Liverpool | Sky Sports", isUnread: false, isSelected: true, isAlt: true, tag: "RUMOUR", spoken: "")
                        MessageRow(dateText: "9 Dec", subject: "El Madrid negocia la renovación", meta: "Gossip | Real Madrid | AS", isUnread: true, isSelected: false, isAlt: false, language: "es", tag: "RUMOUR", spoken: "")
                    }
                    item("FixtureRow, ResultChip and FormStrip") {
                        FixtureRow(model: FixtureRowModel(id: "1", dateText: "Sat 5 Dec", timeText: "15:00", home: "Liverpool", away: "Chelsea", scoreText: "0-2", note: nil, competitionTag: "LGE", venueTag: "H", result: "L", isPlayed: true), isAlt: false)
                        FixtureRow(model: FixtureRowModel(id: "2", dateText: "Wed 28 Oct", timeText: "19:45", home: "Liverpool", away: "Brighton", scoreText: "1-1", note: "Round of 16, Liverpool won 6-5 on pens", competitionTag: "EFL", venueTag: "H", result: "W", isPlayed: true), isAlt: true)
                        FixtureRow(model: FixtureRowModel(id: "3", dateText: "Sat 12 Dec", timeText: "20:00", home: "Porto", away: "Liverpool", scoreText: nil, note: "League phase MD6", competitionTag: "UCL", venueTag: "A", result: nil, isPlayed: false), isAlt: false)
                        FormStrip(name: "Liverpool", swatchHex: "C8102E", form: ["L", "W", "W", "D", "W"])
                    }
                    item("SortableHeader and TableRow") {
                        HStack(spacing: 0) {
                            SortableHeader(title: "Pos", isActive: true, ascending: true) {}
                            SortableHeader(title: "Club", isActive: false, ascending: true, alignment: .leading) {}
                            SortableHeader(title: "Pts", isActive: false, ascending: false) {}
                        }
                        TableRowView(model: TableRowModel(id: "a", position: 1, name: "Arsenal", played: 15, won: 11, drawn: 2, lost: 2, goalsFor: 30, goalsAgainst: 11, points: 35, zone: CM.zoneCL), isAlt: false, showsGoals: true)
                        TableRowView(model: TableRowModel(id: "b", position: 3, name: "Liverpool", played: 15, won: 9, drawn: 3, lost: 3, goalsFor: 28, goalsAgainst: 16, points: 30, highlightHex: "C8102E", favouriteHex: "F6EB61", zone: CM.zoneCL), isAlt: true, showsGoals: true)
                        TableRowView(model: TableRowModel(id: "c", position: 18, name: "Hull", played: 15, won: 2, drawn: 4, lost: 9, goalsFor: 12, goalsAgainst: 29, points: 7, hasAdjustment: true, zone: CM.zoneDrop), isAlt: false, showsGoals: true)
                    }
                    item("AIBadge, ConfidenceChip and tags") {
                        HStack {
                            AIBadge(provider: "on-device")
                            AIBadge(provider: "Anthropic")
                            ConfidenceChip(confidence: .strong)
                            ConfidenceChip(confidence: .mixed)
                            ConfidenceChip(confidence: .thin)
                            LanguageTag(code: "it")
                            TextTag(text: "UCL")
                        }
                    }
                    item("SunkenField and BevelCheckbox") {
                        SunkenField(placeholder: "Search all clubs", text: $text)
                        BevelCheckbox(label: "Nott'm Forest", isOn: ticked, swatchHex: "DD0000", detail: "15th") { ticked.toggle() }
                    }
                    item("PopupMenu") {
                        PopupGallerySample()
                    }
                    item("BlockProgressBar and ProcessingBox") {
                        BlockProgressBar(progress: 0.4)
                        ProcessingBox(step: "Reading the papers", progress: 0.6)
                    }
                    item("MessageBox") {
                        MessageBox(model: MessageBoxModel(title: "Manager 26/27", text: "You can monitor up to 5 clubs. Untick one before adding another.", buttons: [MessageBoxButton(title: "OK"), MessageBoxButton(title: "Cancel")]), dismiss: {})
                    }
                    item("Panel") {
                        Panel { Text(verbatim: "Liverpool have 3 new messages.").font(CMFont.body).foregroundStyle(CM.ink) }
                    }
                    item("StatusBar and OfflineBar") {
                        OfflineBar()
                        StatusBar(dateText: "Thu 10 Dec 2026", editionText: "Evening edition, updated 18:52", onContinue: {}, onRefresh: {})
                    }
                    item("ScanlineOverlay") {
                        Rectangle().fill(CM.row).frame(height: 44).overlay(ScanlineOverlay())
                    }
                }
                .padding(8)
            }
            .background(CM.panel)
        }
    }

    private func item<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(CMFont.smallBold).foregroundStyle(CM.dim)
            content()
        }
    }
}

/// A static copy of the drop-down panel's look for the gallery.
private struct PopupGallerySample: View {
    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: "Favourites 3 of 5")
                .font(CMFont.smallBold)
                .foregroundStyle(Color(hex: 0x333333))
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .padding(.horizontal, 8)
                .background(Color(hex: 0xAFAFAF))
            row("Liverpool", selected: true)
            row("Real Madrid", selected: false)
            row("All favourites", selected: false)
            row("Select league and club...", selected: false)
        }
        .frame(width: 230)
        .background(CM.dialog)
        .bevel()
    }

    private func row(_ title: String, selected: Bool) -> some View {
        Text(title)
            .font(CMFont.meta)
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .background(selected ? CM.select : Color.clear)
    }
}

#Preview("Design Gallery") {
    DesignGallery().background(CM.background)
}

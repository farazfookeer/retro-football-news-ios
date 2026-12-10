import SwiftUI

/// Turns stored matches into the display rows used by Fixtures and Results.
@MainActor
enum MatchDisplay {
    /// - Parameter perspective: the followed club the row is "about", for the H/A tag and W/D/L chip.
    static func row(_ match: MatchRecord, perspective: String?, app: AppState, showResultChip: Bool) -> FixtureRowModel {
        let home = app.displayName(match.homeSlug, fallback: match.homeName)
        let away = app.displayName(match.awaySlug, fallback: match.awayName)
        let competition = Competition(rawValue: match.competition) ?? .other
        var score: String?
        if let h = match.homeGoals, let a = match.awayGoals {
            score = "\(h)-\(a)"
        }
        var notes: [String] = []
        if competition != .league { notes.append(match.roundLabel) }
        if let extras = match.extrasNote(homeName: home, awayName: away) { notes.append(extras) }
        if match.source == MatchSource.clubCalendar { notes.append(L("club calendar")) }
        let dateText = match.hasTime ? Wording.weekdayDay(match.date) : Wording.weekdayDayUTC(match.date)
        var timeText = match.hasTime ? Wording.time(match.date) : L("TBC")
        if !match.isPlayed, match.date < Date().addingTimeInterval(-3 * 3600) { timeText = "-" }
        // "H" and "A" stay as raw values here: FixtureRow compares them to choose its spoken label.
        var venue: String?
        if let perspective, match.involves(perspective) {
            venue = match.homeSlug == perspective ? "H" : "A"
        }
        return FixtureRowModel(
            id: match.key,
            dateText: dateText,
            timeText: timeText,
            home: home,
            away: away,
            scoreText: score,
            note: notes.isEmpty ? nil : notes.joined(separator: ", "),
            competitionTag: competition.tag,
            venueTag: venue,
            result: showResultChip ? perspective.flatMap { match.outcome(for: $0) } : nil,
            isPlayed: match.isPlayed
        )
    }

    /// The followed club a match row should be read from: the filtered club, else the first favourite involved.
    static func perspective(for match: MatchRecord, filter: String?, favourites: [String]) -> String? {
        if let filter, match.involves(filter) { return filter }
        return favourites.first { match.involves($0) }
    }
}

/// Club and competition filters shared by Fixtures and Results.
struct MatchFilterBar: View {
    @Binding var club: String??
    @Binding var competition: Competition?
    var available: [Competition]
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    static func effectiveClub(_ club: String??, activeClub: String?) -> String? {
        if let club { return club }
        return activeClub
    }

    var body: some View {
        let currentClub = Self.effectiveClub(club, activeClub: settings.activeClub)
        var clubItems = [PopupItem(id: "all", title: L("All clubs"), isSelected: currentClub == nil)]
        for team in app.followed {
            clubItems.append(PopupItem(id: team.slug, title: team.displayName(classic: settings.classicNames), isSelected: currentClub == team.slug, swatchHex: team.primaryHex))
        }
        var competitionItems = [PopupItem(id: "all", title: L("All competitions"), isSelected: competition == nil)]
        for item in available {
            competitionItems.append(PopupItem(id: item.rawValue, title: item.displayName, isSelected: competition == item))
        }
        return HStack(spacing: 3) {
            PopupMenuButton(label: currentClub.map { app.displayName($0) } ?? L("All clubs"), items: clubItems, expands: true) { id in
                club = .some(id == "all" ? nil : id)
            }
            PopupMenuButton(label: competition?.displayName ?? L("All competitions"), items: competitionItems, expands: true) { id in
                competition = id == "all" ? nil : Competition(rawValue: id)
            }
        }
        .padding(3)
        .background(CM.deep)
    }
}

/// "Copa del Rey: no open data found", so a missing competition is never silently absent.
struct MissingDataNote: View {
    /// The club the screen is filtered to, or nil for all followed clubs.
    var club: String?
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    private var missing: [Competition] {
        var all = settings.missingCompetitions.compactMap { Competition(rawValue: $0) }.filter { $0 != .league }
        if let team = app.team(club), let league = LeagueInfo.find(team.leagueCode) {
            let relevant = Set([Competition.championsLeague] + league.cupCompetitions)
            all = all.filter { relevant.contains($0) }
        }
        return all
    }

    var body: some View {
        if !missing.isEmpty, !settings.sampleMode {
            let names = missing.map { $0.displayName }.joined(separator: ", ")
            Text(L("\(names): no open data found. Add a club calendar in Options to fill the gaps."))
                .font(CMFont.small)
                .foregroundStyle(.black)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CM.select)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

import Foundation

/// Turns a club's official fixture calendar (.ics) into match records for that club.
/// Calendars give fixtures reliably, and scores only if the club adds them to the event title.
enum ClubCalendarSource {
    /// Accepts the `webcal://` form clubs publish and turns it into a fetchable URL.
    static func url(from text: String) -> URL? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.lowercased().hasPrefix("webcal://") {
            trimmed = "https://" + trimmed.dropFirst("webcal://".count)
        }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    static func records(
        icsText: String,
        owner: TeamInfo,
        season: String,
        directory: TeamDirectory
    ) -> [MatchRecord] {
        let zone = LeagueInfo.find(owner.leagueCode)?.timeZoneID ?? "UTC"
        let fixtures = ICSParser.parse(icsText, defaultTimeZoneID: zone)
        var records: [MatchRecord] = []

        for fixture in fixtures where SeasonResolver.contains(fixture.start, season: season) {
            guard let competition = ICSParser.competition(from: fixture.competitionText, leagueCode: owner.leagueCode) else {
                continue
            }
            var homeName: String
            var awayName: String
            if let opponent = fixture.opponentOnly, let ownerIsHome = fixture.ownerIsHome {
                homeName = ownerIsHome ? owner.shortName : opponent
                awayName = ownerIsHome ? opponent : owner.shortName
            } else if let home = fixture.homeName, let away = fixture.awayName {
                homeName = home
                awayName = away
            } else {
                continue
            }

            func resolve(_ name: String) -> (slug: String, display: String) {
                if let slug = directory.slug(forLooseName: name) {
                    return (slug, directory.team(slug)?.shortName ?? name)
                }
                return (TextFold.slug(name), name)
            }
            let home = resolve(homeName)
            let away = resolve(awayName)
            // A calendar event that does not involve the club that owns the calendar is not a fixture
            // (for example "Carabao Cup Final" placeholders).
            guard home.slug == owner.slug || away.slug == owner.slug else { continue }
            homeName = home.display
            awayName = away.display

            let isLeague = competition == .league
            var record = MatchRecord(
                competition: competition.rawValue,
                leagueCode: isLeague ? owner.leagueCode : nil,
                season: season,
                round: isLeague ? "League" : (competition == .other ? fixture.competitionText : competition.displayName),
                stage: isLeague ? MatchStage.league : (competition == .championsLeague ? MatchStage.leaguePhase : MatchStage.knockout),
                date: fixture.start,
                hasTime: fixture.hasTime,
                homeSlug: home.slug,
                awaySlug: away.slug,
                homeName: homeName,
                awayName: awayName,
                source: MatchSource.clubCalendar
            )
            // Calendar-only Champions League rows never feed the league-phase table: the stage is unknown.
            if competition == .championsLeague { record.stage = MatchStage.knockout }
            record.homeGoals = fixture.homeGoals
            record.awayGoals = fixture.awayGoals
            records.append(record)
        }
        return records
    }
}

import Foundation

/// One fixture read from a club's calendar, before club names are resolved.
struct CalendarFixture: Hashable {
    var start: Date
    var hasTime: Bool
    var homeName: String?
    var awayName: String?
    /// Set when the event names only the opponent ("Brighton & Hove Albion", location "Away").
    var opponentOnly: String?
    var ownerIsHome: Bool?
    var competitionText: String
    var homeGoals: Int?
    var awayGoals: Int?
    var summary: String
}

/// Small hand-written iCalendar reader for official club fixture calendars.
/// Handles the summary styles clubs use in practice:
///   "Liverpool vs Man Utd - Premier League"
///   "Chelsea v Manchester City" with the competition in DESCRIPTION
///   "AC Milan - Parma [Serie A] TBC"
///   "Brighton & Hove Albion" with LOCATION "Away"
///   "Liverpool 2-1 Leeds" once a club adds the score after full time
enum ICSParser {
    struct Event {
        var properties: [String: String] = [:]
        var parameters: [String: String] = [:]
    }

    static func parse(_ text: String, defaultTimeZoneID: String = "UTC") -> [CalendarFixture] {
        let calendarZone = property(named: "X-WR-TIMEZONE", in: text) ?? defaultTimeZoneID
        return events(in: text).compactMap { fixture(from: $0, defaultTimeZoneID: calendarZone) }
    }

    // MARK: Raw events

    /// Unfolds continuation lines and splits the file into VEVENT property maps.
    static func events(in text: String) -> [Event] {
        let normalised = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var lines: [String] = []
        for raw in normalised.split(separator: "\n", omittingEmptySubsequences: false) {
            if let first = raw.first, first == " " || first == "\t", !lines.isEmpty {
                lines[lines.count - 1] += raw.dropFirst()
            } else {
                lines.append(String(raw))
            }
        }
        var events: [Event] = []
        var current: Event?
        for line in lines {
            if line == "BEGIN:VEVENT" {
                current = Event()
                continue
            }
            if line == "END:VEVENT" {
                if let current { events.append(current) }
                current = nil
                continue
            }
            guard current != nil, let colon = firstUnquotedColon(in: line) else { continue }
            let head = String(line[..<colon])
            let value = String(line[line.index(after: colon)...])
            let headParts = head.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            let name = (headParts.first ?? head).uppercased()
            current?.properties[name] = unescape(value)
            if headParts.count > 1 {
                current?.parameters[name] = headParts.dropFirst().joined(separator: ";")
            }
        }
        return events
    }

    private static func firstUnquotedColon(in line: String) -> String.Index? {
        var inQuotes = false
        for index in line.indices {
            let ch = line[index]
            if ch == "\"" { inQuotes.toggle() }
            if ch == ":", !inQuotes { return index }
        }
        return nil
    }

    private static func property(named name: String, in text: String) -> String? {
        for raw in text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            if raw.hasPrefix(name + ":") {
                return String(raw.dropFirst(name.count + 1)).trimmingCharacters(in: .whitespaces)
            }
            if raw == "BEGIN:VEVENT" { break }
        }
        return nil
    }

    static func unescape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\N", with: "\n")
            .replacingOccurrences(of: "\\,", with: ",")
            .replacingOccurrences(of: "\\" + ";", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }

    // MARK: Dates

    /// DTSTART in UTC ("20261122T163000Z"), with a TZID parameter, floating, or date-only.
    static func date(value: String, parameters: String?, defaultTimeZoneID: String) -> (Date, Bool)? {
        let text = value.trimmingCharacters(in: .whitespaces)
        let digits = text.filter { $0.isNumber }
        guard digits.count >= 8 else { return nil }
        let numbers = Array(digits).map { Int(String($0)) ?? 0 }
        func int(_ from: Int, _ length: Int) -> Int {
            numbers[from..<(from + length)].reduce(0) { $0 * 10 + $1 }
        }
        var components = DateComponents(year: int(0, 4), month: int(4, 2), day: int(6, 2))
        let isDateOnly = !text.contains("T") || (parameters?.uppercased().contains("VALUE=DATE") == true && !text.contains("T"))
        if isDateOnly || digits.count < 12 {
            components.hour = 12
            guard let date = SeasonResolver.utcCalendar.date(from: components) else { return nil }
            return (date, false)
        }
        components.hour = int(8, 2)
        components.minute = int(10, 2)
        var calendar = Calendar(identifier: .gregorian)
        if text.hasSuffix("Z") {
            calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        } else if let parameters, let range = parameters.range(of: "TZID=", options: .caseInsensitive) {
            let zone = parameters[range.upperBound...].split(separator: ";").first.map(String.init) ?? defaultTimeZoneID
            calendar.timeZone = TimeZone(identifier: zone.replacingOccurrences(of: "\"", with: "")) ?? TimeZone(identifier: defaultTimeZoneID) ?? .gmt
        } else {
            calendar.timeZone = TimeZone(identifier: defaultTimeZoneID) ?? .gmt
        }
        guard let date = calendar.date(from: components) else { return nil }
        return (date, true)
    }

    // MARK: Fixtures

    static func fixture(from event: Event, defaultTimeZoneID: String) -> CalendarFixture? {
        guard let rawStart = event.properties["DTSTART"],
              let (start, timed) = date(value: rawStart, parameters: event.parameters["DTSTART"], defaultTimeZoneID: defaultTimeZoneID),
              let rawSummary = event.properties["SUMMARY"]
        else { return nil }
        var summary = rawSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !summary.isEmpty else { return nil }
        let description = event.properties["DESCRIPTION"] ?? ""
        let location = (event.properties["LOCATION"] ?? "").trimmingCharacters(in: .whitespaces)
        let categories = event.properties["CATEGORIES"] ?? ""
        var hasTime = timed
        var competitionText = ""

        // "TBC" or "TBD" at the end means the kick-off time is not confirmed.
        for marker in [" TBC", " TBD", " (TBC)", " (TBD)"] where summary.uppercased().hasSuffix(marker) {
            summary = String(summary.dropLast(marker.count)).trimmingCharacters(in: .whitespaces)
            hasTime = false
        }
        // Competition in square brackets.
        if let open = summary.lastIndex(of: "["), let close = summary.lastIndex(of: "]"), open < close {
            competitionText = String(summary[summary.index(after: open)..<close])
            summary.removeSubrange(open...close)
            summary = summary.trimmingCharacters(in: .whitespaces)
        }

        var ownerIsHome: Bool?
        for (marker, value) in [(" (H)", true), (" (A)", false)] where summary.hasSuffix(marker) {
            summary = String(summary.dropLast(marker.count)).trimmingCharacters(in: .whitespaces)
            ownerIsHome = value
        }
        if ownerIsHome == nil {
            switch location.lowercased() {
            case "home": ownerIsHome = true
            case "away": ownerIsHome = false
            default: break
            }
        }

        var home: String?
        var away: String?
        var homeGoals: Int?
        var awayGoals: Int?

        if let split = splitTeams(summary) {
            home = split.home
            away = split.away
            if competitionText.isEmpty { competitionText = split.trailing }
            homeGoals = split.homeGoals
            awayGoals = split.awayGoals
        }
        if competitionText.isEmpty {
            competitionText = firstLine(of: description)
        }
        if competitionText.isEmpty { competitionText = categories }

        let opponentOnly: String? = (home == nil && ownerIsHome != nil) ? summary : nil
        guard home != nil || opponentOnly != nil else { return nil }

        return CalendarFixture(
            start: start,
            hasTime: hasTime,
            homeName: home,
            awayName: away,
            opponentOnly: opponentOnly,
            ownerIsHome: ownerIsHome,
            competitionText: competitionText,
            homeGoals: homeGoals,
            awayGoals: awayGoals,
            summary: rawSummary
        )
    }

    private static func firstLine(of text: String) -> String {
        let line = text.split(separator: "\n").first.map(String.init) ?? ""
        // Descriptions that are links or marketing copy are not a competition name.
        if line.count > 40 || line.lowercased().contains("http") { return "" }
        return line.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
    }

    struct TeamSplit {
        var home: String
        var away: String
        var trailing: String
        var homeGoals: Int?
        var awayGoals: Int?
    }

    /// Splits "Home vs Away - Competition", "Home v Away", "Home - Away" or "Home 2-1 Away".
    static func splitTeams(_ summary: String) -> TeamSplit? {
        func clean(_ s: Substring) -> String { s.trimmingCharacters(in: .whitespaces) }

        // Score form first: "Liverpool 2-1 Leeds" or "Liverpool 2 - 1 Leeds".
        if let match = summary.firstMatch(of: /^(.+?)\s+(\d{1,2})\s*[-–:]\s*(\d{1,2})\s+(.+)$/) {
            var away = clean(match.4)
            var trailing = ""
            if let dash = away.range(of: " - ") {
                trailing = clean(away[dash.upperBound...])
                away = clean(away[..<dash.lowerBound])
            }
            return TeamSplit(home: clean(match.1), away: away, trailing: trailing, homeGoals: Int(match.2), awayGoals: Int(match.3))
        }
        for separator in [" vs. ", " vs ", " v. ", " v ", " VS ", " V "] {
            if let range = summary.range(of: separator) {
                let home = clean(summary[..<range.lowerBound])
                var away = clean(summary[range.upperBound...])
                var trailing = ""
                for dash in [" - ", " – ", " | "] {
                    if let tail = away.range(of: dash) {
                        trailing = clean(away[tail.upperBound...])
                        away = clean(away[..<tail.lowerBound])
                        break
                    }
                }
                guard !home.isEmpty, !away.isEmpty else { return nil }
                return TeamSplit(home: home, away: away, trailing: trailing)
            }
        }
        for dash in [" - ", " – "] {
            let parts = summary.components(separatedBy: dash).map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty {
                return TeamSplit(home: parts[0], away: parts[1], trailing: "")
            }
            if parts.count == 3, !parts[0].isEmpty, !parts[1].isEmpty {
                return TeamSplit(home: parts[0], away: parts[1], trailing: parts[2])
            }
        }
        return nil
    }

    /// Maps free text such as "UEFA Champions League" or "Carabao Cup" to a competition.
    /// Returns nil for events that are not first-team competitive fixtures.
    static func competition(from text: String, leagueCode: String) -> Competition? {
        let lower = TextFold.fold(text).lowercased()
        let skip = ["friendly", "pre-season", "preseason", "women", "u21", "u23", "u18", "academy", "legends", "amichevole", "testspiel"]
        if skip.contains(where: { lower.contains($0) }) { return nil }
        if lower.contains("champions league") { return .championsLeague }
        if lower.contains("fa cup") { return .faCup }
        if lower.contains("efl cup") || lower.contains("carabao") || lower.contains("league cup") { return .eflCup }
        if lower.contains("copa del rey") { return .copaDelRey }
        if lower.contains("coppa italia") { return .coppaItalia }
        if lower.contains("dfb-pokal") || lower.contains("dfb pokal") { return .dfbPokal }
        if lower.contains("coupe de france") { return .coupeDeFrance }
        let leagueWords = ["premier league", "la liga", "laliga", "serie a", "bundesliga", "ligue 1"]
        if leagueWords.contains(where: { lower.contains($0) }) { return .league }
        return lower.isEmpty ? .league : .other
    }
}

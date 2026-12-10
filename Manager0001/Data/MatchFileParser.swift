import Foundation

/// What a match file is about, so the parser knows how to label and time its matches.
struct MatchFileContext {
    var competition: Competition
    var leagueCode: String?
    var season: String
    var timeZoneID: String

    static func league(_ info: LeagueInfo, season: String) -> MatchFileContext {
        MatchFileContext(competition: .league, leagueCode: info.code, season: season, timeZoneID: info.timeZoneID)
    }

    static func cup(_ competition: Competition, season: String) -> MatchFileContext {
        MatchFileContext(competition: competition, leagueCode: nil, season: season, timeZoneID: competition.timeZoneID)
    }
}

struct MatchFileResult {
    var name: String?
    var matches: [MatchRecord]
    /// Club names that should have matched Teams.json but did not.
    var unmatchedNames: [String]
}

enum MatchFileError: Error, Equatable {
    case notJSON
    case noMatches
}

/// Parser for openfootball football.json files: league seasons, the Champions League and domestic cups.
/// Shape: `{ "name": ..., "matches": [ { round, date, time?, team1, team2, score? } ] }` where score is
/// `{ "ft": [h, a], "ht": [h, a], "et": [h, a], "p": [h, a] }`, a bare `[h, a]`, or empty until played.
enum MatchFileParser {
    static func parse(data: Data, context: MatchFileContext, directory: TeamDirectory) throws -> MatchFileResult {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw MatchFileError.notJSON
        }
        guard let rawMatches = root["matches"] as? [[String: Any]] else {
            throw MatchFileError.noMatches
        }
        var unmatched: [String] = []
        var records: [MatchRecord] = []
        let topFive: Set<String> = ["ENG", "ESP", "ITA", "GER", "FRA"]

        for raw in rawMatches {
            guard let team1 = raw["team1"] as? String, let team2 = raw["team2"] as? String,
                  let dateText = raw["date"] as? String
            else { continue }
            let roundText = (raw["round"] as? String) ?? (raw["group"] as? String) ?? ""
            let (round, stage) = normaliseRound(roundText, competition: context.competition)
            let (date, hasTime) = kickOff(date: dateText, time: raw["time"] as? String, timeZoneID: context.timeZoneID)
            guard let date else { continue }

            func resolve(_ name: String) -> (slug: String, display: String) {
                let clean = TeamDirectory.stripCountry(name)
                if let slug = directory.slug(forFileName: name) { return (slug, clean) }
                // League files must match Teams.json in full. In the Champions League only clubs from
                // the five covered countries are expected to match; cup files include lower divisions.
                var shouldMatch = context.competition == .league
                if context.competition == .championsLeague, let country = TeamDirectory.countryCode(name) {
                    shouldMatch = topFive.contains(country)
                }
                if shouldMatch, !unmatched.contains(clean) { unmatched.append(clean) }
                return (TextFold.slug(clean), clean)
            }

            let home = resolve(team1)
            let away = resolve(team2)
            var record = MatchRecord(
                competition: context.competition.rawValue,
                leagueCode: context.leagueCode,
                season: context.season,
                round: round,
                stage: stage,
                date: date,
                hasTime: hasTime,
                homeSlug: home.slug,
                awaySlug: away.slug,
                homeName: home.display,
                awayName: away.display,
                source: MatchSource.openFootball
            )
            applyScore(raw["score"], to: &record)
            records.append(record)
        }

        if context.competition != .league {
            markTwoLeggedTies(&records)
        }
        return MatchFileResult(name: root["name"] as? String, matches: records, unmatchedNames: unmatched)
    }

    // MARK: Score

    static func applyScore(_ value: Any?, to record: inout MatchRecord) {
        func pair(_ any: Any?) -> (Int, Int)? {
            guard let list = any as? [Any], list.count >= 2,
                  let a = (list[0] as? NSNumber)?.intValue, let b = (list[1] as? NSNumber)?.intValue
            else { return nil }
            return (a, b)
        }
        if let bare = pair(value) {
            record.homeGoals = bare.0
            record.awayGoals = bare.1
            return
        }
        guard let score = value as? [String: Any] else { return }
        if let ft = pair(score["ft"]) {
            record.homeGoals = ft.0
            record.awayGoals = ft.1
        }
        if let ht = pair(score["ht"]) {
            record.halfTime = "\(ht.0)-\(ht.1)"
        }
        if let et = pair(score["et"]) {
            record.extraTime = "\(et.0)-\(et.1) aet"
            if record.homeGoals == nil {
                record.homeGoals = et.0
                record.awayGoals = et.1
            }
        }
        if let pens = pair(score["p"]) {
            record.penalties = "\(pens.0)-\(pens.1)"
        }
    }

    // MARK: Rounds

    /// Turns the file's round text into the label the app shows, and says which stage it belongs to.
    static func normaliseRound(_ text: String, competition: Competition) -> (round: String, stage: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if competition == .league {
            return (trimmed.isEmpty ? "League" : trimmed, MatchStage.league)
        }
        let lower = trimmed.lowercased()
        func number(after word: String) -> String? {
            guard let range = lower.range(of: word) else { return nil }
            let digits = lower[range.upperBound...].drop(while: { !$0.isNumber }).prefix(while: { $0.isNumber })
            return digits.isEmpty ? nil : String(digits)
        }
        if lower.hasPrefix("league") || lower.hasPrefix("group") {
            if lower.hasPrefix("group") { return (trimmed, MatchStage.leaguePhase) }
            if let n = number(after: "matchday") { return ("League phase MD\(n)", MatchStage.leaguePhase) }
            return ("League phase", MatchStage.leaguePhase)
        }
        if lower.contains("playoff") || lower.contains("play-off") {
            return ("Knockout play-off", MatchStage.knockout)
        }
        if lower.contains("round of 16") || lower.contains("last 16") || lower.contains("8th finals") || lower.contains("achtelfinale") {
            return ("Round of 16", MatchStage.knockout)
        }
        if lower.contains("round of 32") { return ("Round of 32", MatchStage.knockout) }
        if lower.contains("round of 64") { return ("Round of 64", MatchStage.knockout) }
        if lower.contains("quarter") || lower.contains("viertelfinale") {
            return ("Quarter-final", MatchStage.knockout)
        }
        if lower.contains("semi") || lower.contains("halbfinale") {
            return ("Semi-final", MatchStage.knockout)
        }
        if lower.hasSuffix("final") || lower == "finale" {
            return ("Final", MatchStage.knockout)
        }
        if trimmed.isEmpty { return (competition.displayName, MatchStage.knockout) }
        // Cup files prefix knockout rounds with "Finals, " in some seasons.
        if let comma = trimmed.range(of: ", ") {
            return (String(trimmed[comma.upperBound...]), MatchStage.knockout)
        }
        return (trimmed, MatchStage.knockout)
    }

    // MARK: Two-legged ties

    /// Finds pairs of knockout matches between the same two clubs in the same round with the venues
    /// swapped, numbers the legs and puts the aggregate score on the second leg.
    static func markTwoLeggedTies(_ records: inout [MatchRecord]) {
        var groups: [String: [Int]] = [:]
        for (index, record) in records.enumerated() where record.stage == MatchStage.knockout {
            let pair = [record.homeSlug, record.awaySlug].sorted().joined(separator: "~")
            groups["\(record.round)|\(pair)", default: []].append(index)
        }
        for indices in groups.values where indices.count == 2 {
            let ordered = indices.sorted { records[$0].date < records[$1].date }
            let first = records[ordered[0]]
            let second = records[ordered[1]]
            guard first.homeSlug == second.awaySlug, first.awaySlug == second.homeSlug else { continue }
            records[ordered[0]].leg = 1
            records[ordered[1]].leg = 2
            guard let fh = first.homeGoals, let fa = first.awayGoals,
                  var sh = second.homeGoals, var sa = second.awayGoals
            else { continue }
            if let extra = second.extraTime, let parsed = MatchRecord.parseScore(extra) {
                sh = parsed.0
                sa = parsed.1
            }
            // Home side of the second leg first.
            records[ordered[1]].aggregate = "\(sh + fa)-\(sa + fh)"
        }
    }

    // MARK: Dates

    static func kickOff(date: String, time: String?, timeZoneID: String) -> (Date?, Bool) {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return (nil, false) }
        var components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        if let time, !time.isEmpty {
            let hm = time.split(separator: ":").compactMap { Int($0) }
            if hm.count >= 2 {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = TimeZone(identifier: timeZoneID) ?? .gmt
                components.hour = hm[0]
                components.minute = hm[1]
                return (calendar.date(from: components), true)
            }
        }
        components.hour = 12
        return (SeasonResolver.utcCalendar.date(from: components), false)
    }
}

extension MatchRecord {
    /// Short note for knockout extras: "1-1 aet", "Liverpool won 6-5 on pens", "agg 3-2".
    func extrasNote(homeName: String, awayName: String) -> String? {
        var parts: [String] = []
        if let extraTime {
            if let parsed = MatchRecord.parseScore(extraTime) {
                let score = "\(parsed.0)-\(parsed.1)"
                parts.append(L("\(score) aet"))
            } else {
                parts.append(extraTime)
            }
        }
        if let penalties, let parsed = MatchRecord.parseScore(penalties) {
            let winner = parsed.0 > parsed.1 ? homeName : awayName
            let score = "\(max(parsed.0, parsed.1))-\(min(parsed.0, parsed.1))"
            parts.append(L("\(winner) won \(score) on pens"))
        }
        if let aggregate {
            parts.append(L("agg \(aggregate)"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// Round label with the leg added for two-legged ties, in the app's language.
    var roundLabel: String {
        let name = MatchRecord.localisedRound(round)
        switch leg {
        case 1: return L("\(name) 1st leg")
        case 2: return L("\(name) 2nd leg")
        default: return name
        }
    }

    /// Rounds are stored in a fixed English form ("Matchday 15", "League phase MD6",
    /// "Quarter-final") and put into the app's language only when shown.
    static func localisedRound(_ round: String) -> String {
        func number(after prefix: String) -> Int? {
            guard round.hasPrefix(prefix) else { return nil }
            return Int(round.dropFirst(prefix.count))
        }
        if let n = number(after: "Matchday ") { return L("Matchday \(n)") }
        if let n = number(after: "League phase MD") { return L("League phase MD\(n)") }
        switch round {
        case "League": return L("League")
        case "League phase": return L("League phase")
        case "Knockout play-off": return L("Knockout play-off")
        case "Round of 64": return L("Round of 64")
        case "Round of 32": return L("Round of 32")
        case "Round of 16": return L("Round of 16")
        case "Quarter-final": return L("Quarter-final")
        case "Semi-final": return L("Semi-final")
        case "Final": return L("Final")
        case "Champions League": return L("Champions League")
        default: return round
        }
    }
}

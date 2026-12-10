import Foundation

/// One step in a league's tie-break order.
enum TieBreak: Equatable {
    case goalDifference
    case goalsFor
    case headToHeadPoints
    case headToHeadGoalDifference
    case headToHeadAwayGoals
    case awayGoals
    case wins
    case awayWins

    var isHeadToHead: Bool {
        switch self {
        case .headToHeadPoints, .headToHeadGoalDifference, .headToHeadAwayGoals: return true
        default: return false
        }
    }
}

/// The tie-break order each competition uses for clubs level on points.
/// Checked against the competitions' own rules on 2026-12-10:
///  - Premier League: goal difference, goals scored, head-to-head points, head-to-head away goals.
///  - La Liga (RFEF Art. 10): head-to-head points, head-to-head goal difference, goal difference, goals scored.
///  - Serie A (FIGC C.U. 244/A): head-to-head points, head-to-head goal difference, goal difference, goals scored.
///  - Bundesliga: goal difference, goals scored, head-to-head aggregate, head-to-head away goals, away goals.
///  - Ligue 1: goal difference, head-to-head points, head-to-head goal difference, goals scored, wins, away wins.
///  - Champions League league phase (UEFA Art. 18): goal difference, goals scored, away goals, wins, away wins.
/// Head-to-head steps only apply once every match among the level clubs has been played; until
/// then the table falls through to the next step, as the leagues do mid-season.
/// Play-offs, fair-play points and drawing of lots are not modelled: the last resort is the club name.
enum TableRules {
    static func order(for code: String) -> [TieBreak] {
        switch code {
        case "ENG": return [.goalDifference, .goalsFor, .headToHeadPoints, .headToHeadAwayGoals]
        case "ESP", "ITA": return [.headToHeadPoints, .headToHeadGoalDifference, .goalDifference, .goalsFor]
        case "GER": return [.goalDifference, .goalsFor, .headToHeadGoalDifference, .headToHeadAwayGoals, .awayGoals]
        case "FRA": return [.goalDifference, .headToHeadPoints, .headToHeadGoalDifference, .goalsFor, .wins, .awayWins]
        case "UCL": return [.goalDifference, .goalsFor, .awayGoals, .wins, .awayWins]
        default: return [.goalDifference, .goalsFor]
        }
    }
}

/// Where the coloured zone markers go in each table.
struct TableZones {
    var championsLeague: ClosedRange<Int>
    var europe: ClosedRange<Int>?
    var playOff: ClosedRange<Int>?
    var relegation: ClosedRange<Int>?
    var note: String

    /// Standard allocation for 2026/27. Extra places depend on UEFA coefficients and cup winners.
    static func zones(for code: String) -> TableZones {
        switch code {
        case "ENG", "ESP", "ITA":
            return TableZones(championsLeague: 1...4, europe: 5...6, playOff: nil, relegation: 18...20,
                              note: L("Green: Champions League. Blue: Europa or Conference League (places can move with cup winners). Red: relegation."))
        case "GER":
            return TableZones(championsLeague: 1...4, europe: 5...6, playOff: 16...16, relegation: 17...18,
                              note: L("Green: Champions League. Blue: Europa or Conference League. Yellow: relegation play-off. Red: relegation."))
        case "FRA":
            return TableZones(championsLeague: 1...4, europe: 5...6, playOff: 16...16, relegation: 17...18,
                              note: L("Green: Champions League (4th enters qualifying). Blue: Europa or Conference League. Yellow: relegation play-off. Red: relegation."))
        case "UCL":
            return TableZones(championsLeague: 1...8, europe: 9...24, playOff: nil, relegation: 25...36,
                              note: L("Green: top 8, straight to the round of 16. Blue: 9 to 24, knockout play-offs. Red: out."))
        default:
            return TableZones(championsLeague: 1...1, europe: nil, playOff: nil, relegation: nil, note: "")
        }
    }
}

/// Computes a league table from this season's results. Pure: no storage, no network.
enum TableCalculator {
    private struct Tally {
        var slug: String
        var name: String
        var played = 0, won = 0, drawn = 0, lost = 0
        var goalsFor = 0, goalsAgainst = 0
        var awayGoals = 0, awayWins = 0
        var results: [(Date, String)] = []
        var adjustment = 0
        var reason: String?
        var points: Int { won * 3 + drawn + adjustment }
        var goalDifference: Int { goalsFor - goalsAgainst }
    }

    /// - Parameters:
    ///   - matches: the matches of one league (or the Champions League league phase). Unplayed ones are ignored for points.
    ///   - rules: tie-break order, usually `TableRules.order(for:)`.
    ///   - adjustments: official points deductions or awards for this league and season.
    static func table(
        matches: [MatchRecord],
        rules: [TieBreak],
        adjustments: [PointsAdjustment] = []
    ) -> [TableRow] {
        var tallies: [String: Tally] = [:]
        func touch(_ slug: String, _ name: String) {
            if tallies[slug] == nil { tallies[slug] = Tally(slug: slug, name: name) }
        }
        for match in matches {
            touch(match.homeSlug, match.homeName)
            touch(match.awaySlug, match.awayName)
            guard let h = match.homeGoals, let a = match.awayGoals else { continue }
            tallies[match.homeSlug]?.played += 1
            tallies[match.awaySlug]?.played += 1
            tallies[match.homeSlug]?.goalsFor += h
            tallies[match.homeSlug]?.goalsAgainst += a
            tallies[match.awaySlug]?.goalsFor += a
            tallies[match.awaySlug]?.goalsAgainst += h
            tallies[match.awaySlug]?.awayGoals += a
            if h > a {
                tallies[match.homeSlug]?.won += 1
                tallies[match.awaySlug]?.lost += 1
                tallies[match.homeSlug]?.results.append((match.date, "W"))
                tallies[match.awaySlug]?.results.append((match.date, "L"))
            } else if h < a {
                tallies[match.awaySlug]?.won += 1
                tallies[match.awaySlug]?.awayWins += 1
                tallies[match.homeSlug]?.lost += 1
                tallies[match.homeSlug]?.results.append((match.date, "L"))
                tallies[match.awaySlug]?.results.append((match.date, "W"))
            } else {
                tallies[match.homeSlug]?.drawn += 1
                tallies[match.awaySlug]?.drawn += 1
                tallies[match.homeSlug]?.results.append((match.date, "D"))
                tallies[match.awaySlug]?.results.append((match.date, "D"))
            }
        }
        for adjustment in adjustments where tallies[adjustment.teamSlug] != nil {
            tallies[adjustment.teamSlug]?.adjustment += adjustment.points
            let existing = tallies[adjustment.teamSlug]?.reason
            tallies[adjustment.teamSlug]?.reason = [existing, adjustment.reason].compactMap { $0 }.joined(separator: "; ")
        }

        let played = matches.filter { $0.isPlayed }
        let byPoints = Dictionary(grouping: Array(tallies.values), by: { $0.points })
        var ordered: [Tally] = []
        for points in byPoints.keys.sorted(by: >) {
            let group = byPoints[points] ?? []
            ordered += resolve(group, rules: rules, step: 0, played: played, allMatches: matches)
        }

        return ordered.enumerated().map { index, tally in
            let form = tally.results.sorted { $0.0 > $1.0 }.prefix(5).map { $0.1 }
            return TableRow(
                position: index + 1,
                teamSlug: tally.slug,
                teamName: tally.name,
                played: tally.played,
                won: tally.won,
                drawn: tally.drawn,
                lost: tally.lost,
                goalsFor: tally.goalsFor,
                goalsAgainst: tally.goalsAgainst,
                points: tally.points,
                adjustment: tally.adjustment,
                adjustmentReason: tally.reason,
                form: Array(form),
                awayGoals: tally.awayGoals,
                awayWins: tally.awayWins
            )
        }
    }

    /// Orders a group of clubs level on points (and on every earlier step).
    private static func resolve(
        _ group: [Tally], rules: [TieBreak], step: Int, played: [MatchRecord], allMatches: [MatchRecord]
    ) -> [Tally] {
        if group.count <= 1 { return group }
        guard step < rules.count else {
            return group.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        let rule = rules[step]
        let slugs = Set(group.map { $0.slug })
        var values: [String: Int] = [:]

        if rule.isHeadToHead {
            guard headToHeadComplete(slugs: slugs, allMatches: allMatches) else {
                return resolve(group, rules: rules, step: step + 1, played: played, allMatches: allMatches)
            }
            let mutual = played.filter { slugs.contains($0.homeSlug) && slugs.contains($0.awaySlug) }
            for slug in slugs { values[slug] = 0 }
            for match in mutual {
                guard let h = match.homeGoals, let a = match.awayGoals else { continue }
                switch rule {
                case .headToHeadPoints:
                    if h > a { values[match.homeSlug, default: 0] += 3 }
                    else if h < a { values[match.awaySlug, default: 0] += 3 }
                    else {
                        values[match.homeSlug, default: 0] += 1
                        values[match.awaySlug, default: 0] += 1
                    }
                case .headToHeadGoalDifference:
                    values[match.homeSlug, default: 0] += h - a
                    values[match.awaySlug, default: 0] += a - h
                case .headToHeadAwayGoals:
                    values[match.awaySlug, default: 0] += a
                default:
                    break
                }
            }
        } else {
            for tally in group {
                switch rule {
                case .goalDifference: values[tally.slug] = tally.goalDifference
                case .goalsFor: values[tally.slug] = tally.goalsFor
                case .awayGoals: values[tally.slug] = tally.awayGoals
                case .wins: values[tally.slug] = tally.won
                case .awayWins: values[tally.slug] = tally.awayWins
                default: values[tally.slug] = 0
                }
            }
        }

        let buckets = Dictionary(grouping: group, by: { values[$0.slug] ?? 0 })
        var result: [Tally] = []
        for value in buckets.keys.sorted(by: >) {
            let bucket = buckets[value] ?? []
            if bucket.count == 1 {
                result += bucket
            } else if rule.isHeadToHead, bucket.count < group.count {
                // A smaller group is still level: start the order again among just those clubs.
                result += resolve(bucket, rules: rules, step: 0, played: played, allMatches: allMatches)
            } else {
                result += resolve(bucket, rules: rules, step: step + 1, played: played, allMatches: allMatches)
            }
        }
        return result
    }

    /// True when every pair in the group has met as often as the fixture list says they will, and at least once.
    private static func headToHeadComplete(slugs: Set<String>, allMatches: [MatchRecord]) -> Bool {
        let mutual = allMatches.filter { slugs.contains($0.homeSlug) && slugs.contains($0.awaySlug) }
        guard !mutual.isEmpty, mutual.allSatisfy({ $0.isPlayed }) else { return false }
        let list = Array(slugs)
        for i in 0..<list.count {
            for j in (i + 1)..<list.count {
                let met = mutual.contains { $0.involves(list[i]) && $0.involves(list[j]) }
                if !met { return false }
            }
        }
        return true
    }
}

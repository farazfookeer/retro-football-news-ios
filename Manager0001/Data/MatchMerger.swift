import Foundation

/// Merges whole-competition matches (fixture feed or open match files) with club calendar matches.
/// The same match is recognised by both clubs plus a date within one day. The competition source wins for
/// scores, the club calendar wins for kick-off times (calendars update faster for TV changes).
enum MatchMerger {
    static func merge(open: [MatchRecord], calendar: [MatchRecord]) -> [MatchRecord] {
        var merged = open
        var index: [String: [Int]] = [:]
        for (i, record) in merged.enumerated() {
            index[pairKey(record), default: []].append(i)
        }
        let day: TimeInterval = 86_400

        for event in calendar {
            let candidates = index[pairKey(event)] ?? []
            let hit = candidates.first { i in
                abs(dayStart(merged[i].date).timeIntervalSince(dayStart(event.date))) <= day
            }
            if let hit {
                var existing = merged[hit]
                if event.hasTime {
                    existing.date = event.date
                    existing.hasTime = true
                }
                if !existing.isPlayed, event.isPlayed {
                    existing.homeGoals = event.homeGoals
                    existing.awayGoals = event.awayGoals
                }
                merged[hit] = existing
            } else {
                merged.append(event)
                index[pairKey(event), default: []].append(merged.count - 1)
            }
        }
        return merged
    }

    /// Calendars of two followed clubs can both list the same match. Keep one copy.
    static func dedupeCalendar(_ events: [MatchRecord]) -> [MatchRecord] {
        merge(open: [], calendar: events)
    }

    private static func pairKey(_ record: MatchRecord) -> String {
        "\(record.homeSlug)|\(record.awaySlug)"
    }

    private static func dayStart(_ date: Date) -> Date {
        SeasonResolver.utcCalendar.startOfDay(for: date)
    }
}

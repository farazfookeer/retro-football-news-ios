import Foundation

/// Works out the current season string. Seasons run July to June: in December 2026 it is "2026-27".
enum SeasonResolver {
    static func season(for date: Date, calendar: Calendar = utcCalendar) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let start = month >= 7 ? year : year - 1
        return String(format: "%04d-%02d", start, (start + 1) % 100)
    }

    /// First and last moment of the season, used to throw away calendar events from other seasons.
    static func bounds(of season: String, calendar: Calendar = utcCalendar) -> (start: Date, end: Date)? {
        guard let startYear = Int(season.prefix(4)) else { return nil }
        guard let start = calendar.date(from: DateComponents(year: startYear, month: 7, day: 1)),
              let end = calendar.date(from: DateComponents(year: startYear + 1, month: 7, day: 1))
        else { return nil }
        return (start, end)
    }

    static func contains(_ date: Date, season: String) -> Bool {
        guard let range = bounds(of: season) else { return false }
        return date >= range.start && date < range.end
    }

    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }
}

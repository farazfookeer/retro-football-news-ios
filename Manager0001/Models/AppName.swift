import Foundation

/// The app's working title always carries today's season: "Manager 26/27" during 2026/27.
/// Seasons run July to June. Kept free of other app types so the widget extension can use it too.
enum AppName {
    /// "26/27" for any date from July 2026 to June 2027.
    static func seasonLabel(for date: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let start = month >= 7 ? year : year - 1
        return String(format: "%02d/%02d", start % 100, (start + 1) % 100)
    }

    static func title(for date: Date = Date()) -> String {
        "Manager \(seasonLabel(for: date))"
    }
}

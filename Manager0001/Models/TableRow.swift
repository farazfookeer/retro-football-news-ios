import Foundation

struct TableRow: Identifiable, Hashable { // computed, not stored
    var id: String { teamSlug }
    var position: Int
    var teamSlug: String
    var teamName: String // display fallback for clubs not in Teams.json
    var played: Int
    var won: Int
    var drawn: Int
    var lost: Int
    var goalsFor: Int
    var goalsAgainst: Int
    var points: Int
    var adjustment: Int // from PointsAdjustments.json, usually 0
    var adjustmentReason: String?
    var form: [String] // last five, newest first
    var awayGoals: Int = 0
    var awayWins: Int = 0

    var goalDifference: Int { goalsFor - goalsAgainst }
}

/// One official points deduction or award.
struct PointsAdjustment: Codable, Hashable, Identifiable {
    var league: String
    var season: String
    var teamSlug: String
    var points: Int
    var reason: String

    var id: String { "\(league)|\(season)|\(teamSlug)|\(reason)" }
}

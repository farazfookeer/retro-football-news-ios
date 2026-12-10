import Foundation
import Testing
@testable import Manager0001

@Suite struct TableCalculatorTests {
    private func order(_ matches: [MatchRecord], _ league: String, adjustments: [PointsAdjustment] = []) -> [String] {
        TableCalculator.table(matches: matches, rules: TableRules.order(for: league), adjustments: adjustments).map { $0.teamSlug }
    }

    private let m = Fixtures.match

    @Test func threePointsForAWinOneForADraw() {
        let table = TableCalculator.table(
            matches: [m("a", 2, 0, "b", 0, "ENG"), m("b", 1, 1, "c", 1, "ENG"), m("c", 0, 3, "a", 2, "ENG"), m("a", nil, nil, "c", 9, "ENG")],
            rules: TableRules.order(for: "ENG")
        )
        #expect(table.map { $0.teamSlug } == ["a", "b", "c"])
        let a = table[0]
        #expect(a.position == 1)
        #expect(a.played == 2)
        #expect(a.won == 2)
        #expect(a.points == 6)
        #expect(a.goalsFor == 5)
        #expect(a.goalsAgainst == 0)
        #expect(a.goalDifference == 5)
        #expect(table[1].points == 1)
        #expect(table[1].drawn == 1)
        #expect(table[1].lost == 1)
        #expect(table[2].points == 1)
        // Unplayed fixtures never count.
        #expect(table[2].played == 2)
    }

    @Test func formIsTheLastFiveNewestFirst() {
        let matches = [
            m("a", 1, 0, "b", 1, "ENG"), m("a", 0, 0, "b", 2, "ENG"), m("b", 2, 0, "a", 3, "ENG"),
            m("a", 3, 0, "b", 4, "ENG"), m("a", 1, 1, "b", 5, "ENG"), m("b", 0, 1, "a", 6, "ENG")
        ]
        let table = TableCalculator.table(matches: matches, rules: TableRules.order(for: "ENG"))
        #expect(table.first { $0.teamSlug == "a" }?.form == ["W", "D", "W", "L", "D"])
        #expect(table.first { $0.teamSlug == "b" }?.form == ["L", "D", "L", "W", "D"])
    }

    // The same four results, read by each league's own rules.
    // a and b finish level on 4 points. b has the better goal difference; a won the head-to-head.
    private var headToHeadAgainstGoalDifference: [MatchRecord] {
        [m("a", 1, 0, "b", 0, "X"), m("b", 0, 0, "a", 1, "X"), m("b", 5, 0, "c", 2, "X"), m("c", 1, 0, "a", 3, "X")]
    }

    @Test func premierLeagueUsesGoalDifferenceBeforeHeadToHead() {
        #expect(Array(order(headToHeadAgainstGoalDifference, "ENG").prefix(2)) == ["b", "a"])
    }

    @Test func laLigaUsesHeadToHeadBeforeGoalDifference() {
        #expect(Array(order(headToHeadAgainstGoalDifference, "ESP").prefix(2)) == ["a", "b"])
    }

    @Test func serieAUsesHeadToHeadBeforeGoalDifference() {
        #expect(Array(order(headToHeadAgainstGoalDifference, "ITA").prefix(2)) == ["a", "b"])
    }

    @Test func bundesligaUsesGoalDifferenceBeforeHeadToHead() {
        #expect(Array(order(headToHeadAgainstGoalDifference, "GER").prefix(2)) == ["b", "a"])
    }

    @Test func ligue1UsesGoalDifferenceFirst() {
        #expect(Array(order(headToHeadAgainstGoalDifference, "FRA").prefix(2)) == ["b", "a"])
    }

    @Test func headToHeadWaitsUntilBothMatchesArePlayed() {
        // Mid-season in Spain: the return match is still to come, so goal difference decides for now.
        let matches = [m("a", 1, 0, "b", 0, "ESP"), m("b", nil, nil, "a", 30, "ESP"), m("b", 5, 0, "c", 2, "ESP")]
        #expect(Array(order(matches, "ESP").prefix(2)) == ["b", "a"])
    }

    @Test func premierLeagueGoalsScoredThenHeadToHead() {
        // Level on points and goal difference: more goals scored goes first.
        let goals = [m("a", 3, 2, "c", 0, "ENG"), m("b", 1, 0, "d", 0, "ENG")]
        #expect(Array(order(goals, "ENG").prefix(1)) == ["a"])

        // Level on points, goal difference and goals scored: head-to-head points decide.
        let points = [m("a", 1, 0, "b", 0, "ENG"), m("b", 1, 1, "a", 1, "ENG"), m("b", 1, 0, "c", 2, "ENG"), m("c", 1, 0, "a", 3, "ENG")]
        #expect(Array(order(points, "ENG").prefix(2)) == ["a", "b"])

        // Head-to-head points level too: away goals in the head-to-head decide.
        let away = [m("a", 2, 1, "b", 0, "ENG"), m("b", 1, 0, "a", 1, "ENG")]
        #expect(order(away, "ENG") == ["b", "a"])
    }

    @Test func bundesligaHeadToHeadAfterGoalsScored() {
        // Level on points, goal difference and goals scored; the aggregate is 2-2, so away goals decide.
        let matches = [m("a", 2, 1, "b", 0, "GER"), m("b", 1, 0, "a", 1, "GER")]
        #expect(order(matches, "GER") == ["b", "a"])
    }

    @Test func ligue1HeadToHeadComesBeforeGoalsScored() {
        // a and b are level on points and goal difference. b has scored more, but a won the head-to-head.
        let matches = [m("a", 1, 0, "b", 0, "FRA"), m("b", 0, 0, "a", 1, "FRA"), m("b", 3, 2, "c", 2, "FRA"), m("a", 0, 1, "d", 3, "FRA")]
        let france = order(matches, "FRA")
        #expect(france.firstIndex(of: "a")! < france.firstIndex(of: "b")!)
        // The Premier League would put b first on goals scored.
        let england = order(matches, "ENG")
        #expect(england.firstIndex(of: "b")! < england.firstIndex(of: "a")!)
    }

    @Test func serieAFallsBackToGoalDifferenceWhenHeadToHeadIsLevel() {
        let matches = [m("a", 1, 0, "b", 0, "ITA"), m("b", 1, 0, "a", 1, "ITA"), m("a", 3, 0, "c", 2, "ITA"), m("b", 1, 0, "c", 3, "ITA")]
        #expect(Array(order(matches, "ITA").prefix(2)) == ["a", "b"])
    }

    @Test func laLigaMiniLeagueForThreeClubs() {
        // a, b and c each beat one of the others twice, so all three have 6 points from 6 head-to-head points.
        // Head-to-head goal difference: a +2, c 0, b -2. Overall goal difference would say c, b, a.
        let matches = [
            m("a", 3, 0, "b", 0, "ESP"), m("b", 0, 1, "a", 1, "ESP"),
            m("b", 1, 0, "c", 2, "ESP"), m("c", 0, 1, "b", 3, "ESP"),
            m("c", 1, 0, "a", 4, "ESP"), m("a", 0, 1, "c", 5, "ESP"),
            m("d", 6, 0, "a", 6, "ESP"), m("d", 1, 0, "b", 7, "ESP"), m("d", 1, 0, "c", 8, "ESP")
        ]
        #expect(order(matches, "ESP") == ["d", "a", "c", "b"])
        #expect(order(matches, "ENG") == ["d", "c", "b", "a"])
    }

    @Test func championsLeaguePhaseUsesAwayGoalsThenWins() {
        // x and y: 3 points, 2 scored, 2 conceded. x scored its goals away.
        let matches = [m("p", 0, 2, "x", 0, "UCL"), m("x", 0, 2, "q", 1, "UCL"), m("y", 2, 0, "r", 2, "UCL"), m("s", 2, 0, "y", 3, "UCL")]
        let table = order(matches, "UCL")
        #expect(table.firstIndex(of: "x")! < table.firstIndex(of: "y")!)
        #expect(TableRules.order(for: "UCL") == [.goalDifference, .goalsFor, .awayGoals, .wins, .awayWins])
    }

    @Test func pointsAdjustmentsMoveAClubAndKeepTheReason() {
        let matches = [m("a", 2, 0, "b", 0, "ENG"), m("c", 1, 0, "d", 1, "ENG")]
        let adjustment = PointsAdjustment(league: "ENG", season: "2026-27", teamSlug: "a", points: -4, reason: "Breach of financial rules")
        let table = TableCalculator.table(matches: matches, rules: TableRules.order(for: "ENG"), adjustments: [adjustment])
        let a = table.first { $0.teamSlug == "a" }!
        #expect(a.points == -1)
        #expect(a.adjustment == -4)
        #expect(a.adjustmentReason == "Breach of financial rules")
        #expect(table.first?.teamSlug == "c")
        #expect(table.last?.teamSlug == "a")
        #expect(table.first { $0.teamSlug == "c" }?.adjustment == 0)
    }

    @Test func tablesAreBuiltPerLeagueAndForTheChampionsLeaguePhase() {
        var european = m("liverpool", 3, 1, "psv", 0, "ENG")
        european.competition = "UCL"
        european.leagueCode = nil
        european.stage = MatchStage.leaguePhase
        var knockout = european
        knockout.stage = MatchStage.knockout
        knockout.homeSlug = "inter"
        let matches = [m("liverpool", 0, 2, "chelsea", 0, "ENG"), m("arsenal", 1, 0, "leeds-united", 1, "ENG"), m("real-madrid", 2, 2, "barcelona", 0, "ESP"), european, knockout]
        let tables = LeagueTables.compute(matches: matches, adjustments: [], season: "2026-27")
        #expect(tables["ENG"]?.count == 4)
        #expect(tables["ESP"]?.count == 2)
        #expect(tables["ITA"] == nil)
        // Knockout matches never feed the league-phase table.
        #expect(tables["UCL"]?.map { $0.teamSlug } == ["liverpool", "psv"])
        #expect(LeagueTables.positionText(slug: "chelsea", leagueCode: "ENG", tables: tables) == "1st in Premier League")
        #expect(LeagueTables.positionText(slug: "liverpool", leagueCode: "ENG", tables: tables) == "4th in Premier League")
        #expect(LeagueTables.positionText(slug: "inter", leagueCode: "ITA", tables: tables) == "Serie A")
    }

    @Test func ordinals() {
        #expect(Wording.ordinal(1) == "1st")
        #expect(Wording.ordinal(2) == "2nd")
        #expect(Wording.ordinal(3) == "3rd")
        #expect(Wording.ordinal(4) == "4th")
        #expect(Wording.ordinal(11) == "11th")
        #expect(Wording.ordinal(12) == "12th")
        #expect(Wording.ordinal(13) == "13th")
        #expect(Wording.ordinal(20) == "20th")
        #expect(Wording.ordinal(21) == "21st")
    }
}

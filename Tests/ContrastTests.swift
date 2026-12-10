import Foundation
import Testing
@testable import Manager0001

@Suite struct ContrastTests {
    @Test func blackOnWhiteIsTwentyOneToOne() {
        #expect(abs(Contrast.ratio(.black, .white) - 21) < 0.01)
        #expect(abs(Contrast.ratio(.white, .white) - 1) < 0.0001)
        // Order does not matter.
        #expect(Contrast.ratio(.white, .black) == Contrast.ratio(.black, .white))
    }

    @Test func parsesHex() {
        #expect(RGB(hex: "#C8102E") == RGB(hex: "c8102e"))
        #expect(RGB(hex: "FFF") == .white)
        #expect(RGB(hex: "000000") == .black)
        #expect(RGB(hex: "C8102") == nil)
        #expect(RGB(hex: "ZZZZZZ") == nil)
        #expect(RGB(hex: "C8102E")?.hexString == "C8102E")
    }

    @Test func darkensByAFraction() {
        let grey = RGB(hex: "808080")!.darkened(by: 0.5)
        #expect(grey.hexString == "404040")
        #expect(RGB.white.darkened(by: 0.3).hexString == "B3B3B3")
    }

    @Test func picksWhiteOrBlackTextThatPasses() {
        // Liverpool red: white text.
        #expect(Contrast.readableText(onHex: "C8102E") == .white)
        // White and yellow clubs: black text.
        #expect(Contrast.readableText(onHex: "FFFFFF") == .black)
        #expect(Contrast.readableText(onHex: "FDE100") == .black)
        // Dark navy: white text.
        #expect(Contrast.readableText(onHex: "132257") == .white)
    }

    @Test func everyClubHeaderPassesFourPointFiveToOne() {
        // The header runs from the primary colour to a 30% darker primary. The chosen text
        // colour must pass 4.5:1 on both ends for every bundled club.
        for team in Fixtures.teams {
            guard let primary = RGB(hex: team.primaryHex) else {
                Issue.record("Bad primary colour for \(team.slug)")
                continue
            }
            _ = primary
            let palette = Contrast.headerPalette(primaryHex: team.primaryHex)
            let worst = min(Contrast.ratio(palette.text, palette.top), Contrast.ratio(palette.text, palette.bottom))
            #expect(worst >= 4.5, "\(team.slug) header contrast is \(worst)")
            #expect(palette.bottom == palette.top.darkened(by: 0.3))
            #expect(RGB(hex: team.secondaryHex) != nil, "Bad secondary colour for \(team.slug)")
        }
    }

    @Test func gameTextColoursPassOnThePanels() {
        let row = RGB(hex: "243A8C")!
        let rowAlt = RGB(hex: "1F3380")!
        let dim = RGB(hex: "B8C4F0")!
        let select = RGB(hex: "F6E05E")!
        #expect(Contrast.ratio(.white, row) >= 4.5)
        #expect(Contrast.ratio(dim, row) >= 4.5)
        #expect(Contrast.ratio(dim, rowAlt) >= 4.5)
        // Black text on the yellow selection bar.
        #expect(Contrast.ratio(.black, select) >= 4.5)
    }
}

import SwiftUI

/// A plain heraldic shield outline. Used for every club so no real crest is ever drawn.
struct ShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + h * 0.55))
        p.addQuadCurve(
            to: CGPoint(x: rect.midX, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.minY + h * 0.88)
        )
        p.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY + h * 0.55),
            control: CGPoint(x: rect.minX, y: rect.minY + h * 0.88)
        )
        p.closeSubpath()
        _ = w
        return p
    }
}

/// Generated badge: a shield in the club's two colours with its short code and founding year.
struct ClubBadge: View {
    var code: String
    var founded: Int?
    var primaryHex: String
    var secondaryHex: String
    var size: CGFloat = 56

    private var primary: Color { Color(hexString: primaryHex) }
    private var secondary: Color { Color(hexString: secondaryHex) }
    private var codeColour: Color {
        let rgb = Contrast.readableText(onHex: primaryHex)
        return rgb == .white ? .white : .black
    }
    private var bandText: Color {
        let rgb = Contrast.readableText(onHex: secondaryHex)
        return rgb == .white ? .white : .black
    }

    var body: some View {
        ZStack {
            ShieldShape().fill(primary)
            // Secondary colour band across the top of the shield.
            ShieldShape()
                .fill(secondary)
                .mask(alignment: .top) {
                    Rectangle().frame(height: size * 0.26)
                }
            ShieldShape().stroke(Color.black, lineWidth: max(1.5, size * 0.035))
            VStack(spacing: 0) {
                if let founded {
                    Text(L("EST. \(String(founded))"))
                        .font(.custom("Verdana-Bold", fixedSize: max(5, size * 0.115)))
                        .foregroundStyle(bandText)
                        // Longer forms in other languages ("GEGR.", "DEPUIS") shrink to fit the band.
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, size * 0.04)
                        .frame(height: size * 0.26)
                } else {
                    Color.clear.frame(height: size * 0.26)
                }
                Text(code)
                    .font(.custom("Verdana-Bold", fixedSize: size * (code.count > 3 ? 0.24 : 0.3)))
                    .foregroundStyle(codeColour)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.top, size * 0.06)
                Spacer(minLength: 0)
            }
            .frame(width: size * 0.9, height: size)
        }
        .frame(width: size * 0.9, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("\(code) badge"))
    }
}

#Preview("ClubBadge") {
    HStack(spacing: 12) {
        ClubBadge(code: "LIV", founded: 1892, primaryHex: "C8102E", secondaryHex: "F6EB61")
        ClubBadge(code: "RMA", founded: 1902, primaryHex: "FFFFFF", secondaryHex: "FEBE10")
        ClubBadge(code: "INT", founded: 1908, primaryHex: "0068A8", secondaryHex: "000000", size: 80)
        ClubBadge(code: "BVB", founded: 1909, primaryHex: "FDE100", secondaryHex: "000000", size: 32)
    }
    .padding()
    .background(CM.panel)
}

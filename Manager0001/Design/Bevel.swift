import SwiftUI

/// The 2 pt bevel that gives every control its depth: light on the top-left and dark on the
/// bottom-right when raised, the other way round when sunken or pressed.
struct BevelEdge: View {
    var raised: Bool = true
    var width: CGFloat = 2
    var light: Color = CM.bevelLight
    var dark: Color = CM.bevelDark

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let t = min(width, min(w, h) / 2)
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 0))
                    p.addLine(to: CGPoint(x: w, y: 0))
                    p.addLine(to: CGPoint(x: w - t, y: t))
                    p.addLine(to: CGPoint(x: t, y: t))
                    p.addLine(to: CGPoint(x: t, y: h - t))
                    p.addLine(to: CGPoint(x: 0, y: h))
                    p.closeSubpath()
                }
                .fill(raised ? light : dark)
                Path { p in
                    p.move(to: CGPoint(x: w, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h))
                    p.addLine(to: CGPoint(x: t, y: h - t))
                    p.addLine(to: CGPoint(x: w - t, y: h - t))
                    p.addLine(to: CGPoint(x: w - t, y: t))
                    p.addLine(to: CGPoint(x: w, y: 0))
                    p.closeSubpath()
                }
                .fill(raised ? dark : light)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Adds a square bevel edge on top of the view.
    func bevel(raised: Bool = true, width: CGFloat = 2, light: Color = CM.bevelLight, dark: Color = CM.bevelDark) -> some View {
        overlay(BevelEdge(raised: raised, width: width, light: light, dark: dark))
    }
}

#Preview("Bevel") {
    HStack(spacing: 16) {
        Rectangle().fill(CM.btnTop).frame(width: 90, height: 44).bevel()
        Rectangle().fill(Color.white).frame(width: 90, height: 44).bevel(raised: false)
    }
    .padding()
    .background(CM.panel)
}

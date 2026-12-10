import SwiftUI

/// Navy box with a bevel edge. Sunken by default, like the game's list frames.
struct Panel<Content: View>: View {
    var fill: Color = CM.panel
    var raised: Bool = false
    var padding: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill)
            .bevel(raised: raised, light: Color(hex: 0x6C82D8), dark: CM.deep)
    }
}

/// Small helper for the game's empty-state lines.
struct EmptyStateLine: View {
    var text: String

    var body: some View {
        Text(text)
            .font(CMFont.body)
            .foregroundStyle(CM.dim)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
    }
}

#Preview("Panel") {
    VStack(spacing: 10) {
        Panel {
            Text(verbatim: "Liverpool have 3 new messages.")
                .font(CMFont.body)
                .foregroundStyle(CM.ink)
        }
        Panel(raised: true) {
            EmptyStateLine(text: "No fixtures found.")
        }
    }
    .padding()
    .background(CM.background)
}

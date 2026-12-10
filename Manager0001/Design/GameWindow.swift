import SwiftUI

/// The screen container: a thin title strip, a row of bevel menu buttons, the content panel
/// and a status bar. Every screen sits inside one of these instead of iOS navigation chrome.
struct GameWindow<MenuRow: View, Content: View, Footer: View>: View {
    var title: String
    var dateText: String
    var primaryHex: String? = nil
    @ViewBuilder var menuRow: () -> MenuRow
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        VStack(spacing: 0) {
            TitleStrip(title: title, dateText: dateText, primaryHex: primaryHex)
            menuRow()
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            footer()
        }
        .background(CM.background)
    }
}

/// Thin strip at the very top, painted in the active club's colours on club screens.
struct TitleStrip: View {
    var title: String
    var dateText: String
    var primaryHex: String? = nil

    private var colours: [Color] {
        if let primaryHex { return Contrast.headerPalette(primaryHex: primaryHex).colours }
        return [Color(hex: 0x0A246A), Color(hex: 0x3A6EA5)]
    }

    private var ink: Color {
        guard let primaryHex else { return .white }
        return Contrast.headerPalette(primaryHex: primaryHex).ink
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(CMFont.smallBold)
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Text(dateText)
                .font(CMFont.smallBold)
                .foregroundStyle(primaryHex == nil ? CM.select : ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .frame(minHeight: 22)
        // The strip stops at the safe area so the system clock stays readable on pale club colours.
        .background(LinearGradient(colors: colours, startPoint: .leading, endPoint: .trailing), ignoresSafeAreaEdges: [])
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Dark strip under the title: Back and Forward, the club switcher and quick buttons.
struct TopBar<Switcher: View>: View {
    var canGoBack: Bool
    var canGoForward: Bool
    var back: () -> Void
    var forward: () -> Void
    var quickTitle: String = L("Options")
    var quickAction: () -> Void
    @ViewBuilder var switcher: () -> Switcher

    var body: some View {
        HStack(spacing: 3) {
            BevelButton(title: L("Back"), action: back)
                .disabled(!canGoBack)
            BevelButton(title: L("Fwd"), action: forward)
                .disabled(!canGoForward)
                .accessibilityLabel(L("Forward"))
            switcher()
            BevelButton(title: quickTitle, action: quickAction)
        }
        .padding(3)
        .background(CM.deep)
    }
}

/// Bottom status bar: in-game date, edition label and the Continue button.
struct StatusBar: View {
    var dateText: String
    var editionText: String
    var onContinue: () -> Void
    var onRefresh: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(dateText)
                    .font(CMFont.metaBold)
                    .foregroundStyle(CM.select)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(editionText)
                    .font(CMFont.small)
                    .foregroundStyle(CM.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(CM.deep)
            .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: .black)
            .accessibilityElement(children: .combine)
            ContinueButton(action: onContinue, longPress: onRefresh)
        }
        .padding(3)
        .background(Color(hex: 0x16235C))
    }
}

/// Optional CRT scanline effect. Off by default.
struct ScanlineOverlay: View {
    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 0
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.black.opacity(0.22)))
                y += 3
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Yellow bar shown when the last refresh could not reach the network.
struct OfflineBar: View {
    var body: some View {
        Text(L("Offline: showing last edition"))
            .font(CMFont.metaBold)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity, minHeight: 24)
            .background(CM.select)
            .accessibilityAddTraits(.isStaticText)
    }
}

#Preview("GameWindow") {
    GameWindow(title: "Manager 26/27 - News Inbox", dateText: "Thu 10 Dec 2026", primaryHex: "C8102E") {
        TopBar(canGoBack: true, canGoForward: false, back: {}, forward: {}, quickAction: {}) {
            BevelButton(title: "Club: Liverpool ▾", expands: true) {}
        }
    } content: {
        VStack(spacing: 0) {
            SectionBar(title: "News Inbox", meta: "Evening edition, updated 18:52")
            EmptyStateLine(text: "No messages.")
            Spacer()
        }
    } footer: {
        VStack(spacing: 0) {
            OfflineBar()
            StatusBar(dateText: "Thu 10 Dec 2026", editionText: "Evening edition", onContinue: {}, onRefresh: {})
        }
    }
    .overlay(ScanlineOverlay())
}

import SwiftUI

/// Colour families for bevel buttons.
enum BevelTint {
    case grey
    case green
    case yellow

    var top: Color {
        switch self {
        case .grey: return CM.btnTop
        case .green: return Color(hex: 0x3DB83D)
        case .yellow: return Color(hex: 0xFFF2A0)
        }
    }

    var bottom: Color {
        switch self {
        case .grey: return CM.btnBottom
        case .green: return CM.go
        case .yellow: return CM.select
        }
    }

    var text: Color {
        switch self {
        case .grey, .yellow: return .black
        case .green: return .white
        }
    }
}

/// Grey gradient button with a 2 pt bevel that inverts when pressed or selected.
struct BevelButtonStyle: ButtonStyle {
    var selected: Bool = false
    var tint: BevelTint = .grey
    var minHeight: CGFloat = 44
    var horizontalPadding: CGFloat = 10
    var font: Font = CMFont.button
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || selected
        configuration.label
            .font(font)
            .foregroundStyle(isEnabled ? tint.text : Color(hex: 0x7A7A7A))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: minHeight)
            .offset(x: down ? 1 : 0, y: down ? 1 : 0)
            .background(
                LinearGradient(
                    colors: down ? [tint.bottom, tint.top] : [tint.top, tint.bottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .bevel(raised: !down)
            .contentShape(Rectangle())
    }
}

/// The standard game button. Plays the optional click sound.
struct BevelButton: View {
    var title: String
    var selected: Bool = false
    var tint: BevelTint = .grey
    var minHeight: CGFloat = 44
    var expands: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            ClickSound.play()
            action()
        } label: {
            Text(title)
                .frame(maxWidth: expands ? .infinity : nil)
        }
        .buttonStyle(BevelButtonStyle(selected: selected, tint: tint, minHeight: minHeight))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Green bevel button that cycles through the main screens. Long press runs a refresh.
struct ContinueButton: View {
    var action: () -> Void
    var longPress: () -> Void

    var body: some View {
        Text(L("Continue"))
            .font(CMFont.button)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(minWidth: 96, minHeight: 44)
            .background(LinearGradient(colors: [BevelTint.green.top, BevelTint.green.bottom], startPoint: .top, endPoint: .bottom))
            .bevel()
            .contentShape(Rectangle())
            .onTapGesture {
                ClickSound.play()
                action()
            }
            .onLongPressGesture(minimumDuration: 0.6) {
                ClickSound.play()
                longPress()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Continue"))
            .accessibilityHint(L("Moves to the next screen. Press and hold to refresh."))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
            .accessibilityAction(named: L("Refresh")) { longPress() }
    }
}

#Preview("BevelButton") {
    VStack(spacing: 10) {
        HStack {
            BevelButton(title: "Back") {}
            BevelButton(title: "Forward") {}.disabled(true)
            BevelButton(title: "Inbox", selected: true) {}
        }
        ContinueButton(action: {}, longPress: {})
    }
    .padding()
    .background(CM.panel)
}

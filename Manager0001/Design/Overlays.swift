import SwiftUI

/// One row in a popup menu.
struct PopupItem: Identifiable, Hashable {
    var id: String
    var title: String
    var isSelected: Bool = false
    var isHeading: Bool = false
    var swatchHex: String? = nil
    var showsNewTag: Bool = false
}

struct PopupState {
    var anchor: CGRect
    var items: [PopupItem]
    var onSelect: (String) -> Void
}

struct MessageBoxButton: Identifiable {
    var id: String { title }
    var title: String
    var action: () -> Void = {}
}

struct MessageBoxModel {
    var title: String
    var text: String
    var buttons: [MessageBoxButton]
}

struct ProcessingState: Equatable {
    var step: String
    var progress: Double
}

struct ModalPanelModel {
    var title: String
    var content: AnyView
}

/// Holds whatever is floating above the game window: popup menus, message boxes, the
/// processing box and modal panels. Screens ask this object to show them.
@Observable
@MainActor
final class OverlayCenter {
    var popup: PopupState?
    var messageBox: MessageBoxModel?
    var processing: ProcessingState?
    var modal: ModalPanelModel?

    func alert(title: String, text: String) {
        messageBox = MessageBoxModel(title: title, text: text, buttons: [MessageBoxButton(title: L("OK"))])
    }

    func confirm(title: String, text: String, okTitle: String = L("OK"), onOK: @escaping () -> Void) {
        messageBox = MessageBoxModel(
            title: title,
            text: text,
            buttons: [MessageBoxButton(title: okTitle, action: onOK), MessageBoxButton(title: L("Cancel"))]
        )
    }

    func showModal(title: String, @ViewBuilder content: () -> some View) {
        modal = ModalPanelModel(title: title, content: AnyView(content()))
    }

    func dismissAll() {
        popup = nil
        messageBox = nil
        modal = nil
    }
}

/// Name of the coordinate space the shell uses to place popups.
let shellSpace = "shell"

/// Bevel button with a ▾ marker that opens a square grey drop-down panel under itself.
struct PopupMenuButton: View {
    var label: String
    var items: [PopupItem]
    var minHeight: CGFloat = 44
    var expands: Bool = false
    var onSelect: (String) -> Void
    @Environment(OverlayCenter.self) private var overlays
    @State private var frame: CGRect = .zero

    var body: some View {
        Button {
            ClickSound.play()
            overlays.popup = PopupState(anchor: frame, items: items, onSelect: onSelect)
        } label: {
            HStack(spacing: 4) {
                Text(label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if expands { Spacer(minLength: 2) }
                Text("▾").font(.custom("Verdana-Bold", fixedSize: 12))
            }
            .frame(maxWidth: expands ? .infinity : nil)
        }
        .buttonStyle(BevelButtonStyle(minHeight: minHeight, horizontalPadding: 8))
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { frame = geo.frame(in: .named(shellSpace)) }
                    .onChange(of: geo.frame(in: .named(shellSpace))) { _, new in frame = new }
            }
        )
        .accessibilityLabel(label)
        .accessibilityHint(L("Opens a menu"))
    }
}

/// The drop-down panel itself: square, bevelled, black text, yellow selection.
struct PopupMenuPanel: View {
    var state: PopupState
    var bounds: CGSize
    var dismiss: () -> Void

    private let rowHeight: CGFloat = 40

    var body: some View {
        let width = min(max(state.anchor.width, 220), bounds.width - 16)
        let wanted = state.items.reduce(CGFloat(4)) { $0 + ($1.isHeading ? 26 : rowHeight) }
        let spaceBelow = bounds.height - state.anchor.maxY - 8
        let spaceAbove = state.anchor.minY - 8
        let opensDown = spaceBelow >= min(wanted, 200) || spaceBelow >= spaceAbove
        let height = min(wanted, max(opensDown ? spaceBelow : spaceAbove, 120))
        let x = min(max(state.anchor.minX, 8), bounds.width - width - 8)
        let y = opensDown ? state.anchor.maxY : state.anchor.minY - height

        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.001)
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }
                .accessibilityLabel(L("Close menu"))
                .accessibilityAddTraits(.isButton)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(state.items) { item in
                        if item.isHeading {
                            Text(item.title)
                                .font(CMFont.smallBold)
                                .foregroundStyle(Color(hex: 0x333333))
                                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                                .padding(.horizontal, 8)
                                .background(Color(hex: 0xAFAFAF))
                        } else {
                            Button {
                                ClickSound.play()
                                dismiss()
                                state.onSelect(item.id)
                            } label: {
                                HStack(spacing: 6) {
                                    if let hex = item.swatchHex {
                                        Rectangle()
                                            .fill(Color(hexString: hex))
                                            .frame(width: 12, height: 12)
                                            .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                                    }
                                    Text(item.title)
                                        .font(CMFont.meta)
                                        .foregroundStyle(.black)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    if item.showsNewTag { NewTag() }
                                    Spacer(minLength: 0)
                                    if item.isSelected {
                                        Text("✓").font(CMFont.metaBold).foregroundStyle(.black)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PopupRowStyle(selected: item.isSelected))
                            .accessibilityAddTraits(item.isSelected ? .isSelected : [])
                        }
                    }
                }
            }
            .frame(width: width, height: height)
            .background(CM.dialog)
            .bevel()
            .offset(x: x, y: y)
        }
        .frame(width: bounds.width, height: bounds.height, alignment: .topLeading)
    }
}

private struct PopupRowStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed || selected ? CM.select : Color.clear)
    }
}

/// Grey, square, centred game-style dialog with a title strip and bevel buttons.
struct MessageBox: View {
    var model: MessageBoxModel
    var dismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            DialogTitleStrip(title: model.title)
            VStack(spacing: 14) {
                Text(model.text)
                    .font(CMFont.body)
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Spacer(minLength: 0)
                    ForEach(model.buttons) { button in
                        Button {
                            ClickSound.play()
                            dismiss()
                            button.action()
                        } label: {
                            Text(button.title).frame(minWidth: 64)
                        }
                        .buttonStyle(BevelButtonStyle())
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(12)
        }
        .frame(maxWidth: 320)
        .background(CM.dialog)
        .bevel()
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// A larger modal panel in the same style, used where iOS would slide up a sheet.
struct ModalPanel: View {
    var model: ModalPanelModel
    var dismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                DialogTitleStrip(title: model.title)
                Button {
                    ClickSound.play()
                    dismiss()
                } label: {
                    Text(L("Close"))
                }
                .buttonStyle(BevelButtonStyle(minHeight: 44, horizontalPadding: 10))
            }
            .background(Color(hex: 0x3A6EA5))
            model.content
        }
        .frame(maxWidth: 520)
        .background(CM.panel)
        .bevel()
        .accessibilityAddTraits(.isModal)
    }
}

#Preview("MessageBox") {
    ZStack {
        CM.background.ignoresSafeArea()
        MessageBox(
            model: MessageBoxModel(
                title: "Manager 26/27",
                text: "You can monitor up to 5 clubs. Untick one before adding another.",
                buttons: [MessageBoxButton(title: "OK"), MessageBoxButton(title: "Cancel")]
            ),
            dismiss: {}
        )
        .padding()
    }
}

#Preview("PopupMenu") {
    GeometryReader { geo in
        ZStack(alignment: .topLeading) {
            CM.background.ignoresSafeArea()
            PopupMenuPanel(
                state: PopupState(
                    anchor: CGRect(x: 16, y: 60, width: 220, height: 44),
                    items: [
                        PopupItem(id: "h", title: "Favourites 3 of 5", isHeading: true),
                        PopupItem(id: "liverpool", title: "Liverpool", isSelected: true, swatchHex: "C8102E"),
                        PopupItem(id: "real-madrid", title: "Real Madrid", swatchHex: "FFFFFF"),
                        PopupItem(id: "all", title: "All favourites"),
                        PopupItem(id: "pick", title: "Select league and club...")
                    ],
                    onSelect: { _ in }
                ),
                bounds: geo.size,
                dismiss: {}
            )
        }
    }
}

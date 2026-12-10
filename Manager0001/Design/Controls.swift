import SwiftUI

/// Sunken white text field with black Verdana text. Replaces the stock iOS text field look.
struct SunkenField: View {
    var placeholder: String
    @Binding var text: String
    var secure: Bool = false
    var keyboard: UIKeyboardType = .default
    var autocapitalise: Bool = false

    var body: some View {
        Group {
            if secure {
                SecureField("", text: $text, prompt: prompt)
            } else {
                TextField("", text: $text, prompt: prompt)
                    .keyboardType(keyboard)
            }
        }
        .textInputAutocapitalization(autocapitalise ? .words : .never)
        .autocorrectionDisabled()
        .font(CMFont.body)
        .foregroundStyle(.black)
        .tint(.black)
        .padding(.horizontal, 8)
        .frame(minHeight: 44)
        .background(Color.white)
        .bevel(raised: false)
        .accessibilityLabel(placeholder)
    }

    private var prompt: Text {
        Text(placeholder).foregroundColor(Color(hex: 0x777777))
    }
}

/// Bevel checkbox: a sunken white square with a black tick.
struct BevelCheckbox: View {
    var label: String
    var isOn: Bool
    var swatchHex: String? = nil
    var detail: String? = nil
    var action: () -> Void

    var body: some View {
        Button {
            ClickSound.play()
            action()
        } label: {
            HStack(spacing: 8) {
                CheckSquare(isOn: isOn)
                if let swatchHex {
                    Rectangle()
                        .fill(Color(hexString: swatchHex))
                        .frame(width: 12, height: 12)
                        .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                        .accessibilityHidden(true)
                }
                Text(label)
                    .font(CMFont.body)
                    .foregroundStyle(CM.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                if let detail {
                    Text(detail)
                        .font(CMFont.meta)
                        .foregroundStyle(CM.dim)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.map { "\(label), \($0)" } ?? label)
        .accessibilityValue(isOn ? L("Ticked") : L("Not ticked"))
        .accessibilityAddTraits(.isButton)
    }
}

/// The square part of a checkbox, drawn by hand (no SF Symbols).
struct CheckSquare: View {
    var isOn: Bool
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            Rectangle().fill(Color.white)
            if isOn {
                Path { p in
                    p.move(to: CGPoint(x: size * 0.2, y: size * 0.52))
                    p.addLine(to: CGPoint(x: size * 0.42, y: size * 0.76))
                    p.addLine(to: CGPoint(x: size * 0.82, y: size * 0.24))
                }
                .stroke(Color.black, style: StrokeStyle(lineWidth: 2.5, lineCap: .square, lineJoin: .miter))
            }
        }
        .frame(width: size, height: size)
        .bevel(raised: false)
        .accessibilityHidden(true)
    }
}

/// Chunky block progress bar, as the game used while processing a day.
struct BlockProgressBar: View {
    var progress: Double
    var blocks: Int = 16

    var body: some View {
        let filled = Int((min(max(progress, 0), 1) * Double(blocks)).rounded(.down))
        HStack(spacing: 2) {
            ForEach(0..<blocks, id: \.self) { index in
                Rectangle()
                    .fill(index < filled ? Color(hex: 0x1A2A6C) : Color.clear)
                    .frame(height: 16)
            }
        }
        .padding(3)
        .background(Color.white)
        .bevel(raised: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Progress"))
        .accessibilityValue(L("\(Int(progress * 100)) per cent"))
    }
}

/// The "Processing..." box shown during a refresh.
struct ProcessingBox: View {
    var step: String
    var progress: Double

    var body: some View {
        VStack(spacing: 0) {
            DialogTitleStrip(title: L("Processing..."))
            VStack(alignment: .leading, spacing: 10) {
                Text(step)
                    .font(CMFont.body)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, alignment: .leading)
                BlockProgressBar(progress: progress)
            }
            .padding(12)
        }
        .frame(maxWidth: 300)
        .background(CM.dialog)
        .bevel()
        .accessibilityElement(children: .combine)
    }
}

/// Bevel column header that sorts, with a small marker for the active column.
struct SortableHeader: View {
    var title: String
    var isActive: Bool
    var ascending: Bool
    var alignment: Alignment = .center
    var action: () -> Void

    var body: some View {
        Button {
            ClickSound.play()
            action()
        } label: {
            HStack(spacing: 1) {
                Text(title)
                if isActive {
                    Text(ascending ? "▲" : "▼").font(.custom("Verdana", fixedSize: 7))
                }
            }
            .frame(maxWidth: .infinity, alignment: alignment)
        }
        .buttonStyle(BevelButtonStyle(selected: false, minHeight: 30, horizontalPadding: 3, font: CMFont.smallBold))
        .accessibilityLabel(L("Sort by \(title)"))
        .accessibilityValue(isActive ? (ascending ? L("Ascending") : L("Descending")) : "")
    }
}

/// Dark blue title strip used by dialogs and windows.
struct DialogTitleStrip: View {
    var title: String

    var body: some View {
        Text(title)
            .font(CMFont.metaBold)
            .foregroundStyle(.white)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .frame(minHeight: 24)
            .background(LinearGradient(colors: [Color(hex: 0x0A246A), Color(hex: 0x3A6EA5)], startPoint: .leading, endPoint: .trailing))
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Controls") {
    struct Demo: View {
        @State var text = ""
        @State var on = true
        var body: some View {
            VStack(spacing: 10) {
                SunkenField(placeholder: "Search clubs", text: $text)
                BevelCheckbox(label: "Liverpool", isOn: on, swatchHex: "C8102E", detail: "3rd") { on.toggle() }
                BlockProgressBar(progress: 0.45)
                ProcessingBox(step: "Reading the papers", progress: 0.6)
                HStack(spacing: 0) {
                    SortableHeader(title: "Pos", isActive: true, ascending: true) {}
                    SortableHeader(title: "Pts", isActive: false, ascending: false) {}
                }
            }
            .padding()
            .background(CM.background)
        }
    }
    return Demo()
}
